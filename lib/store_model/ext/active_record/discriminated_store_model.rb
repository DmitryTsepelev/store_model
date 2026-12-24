# frozen_string_literal: true

require "store_model/types/discriminated_json"
require "store_model/ext/active_record/discriminated_store_model/type_wrapper"
require "store_model/ext/active_record/discriminated_store_model/original_class_resolver"
require "store_model/ext/active_record/discriminated_store_model/retyping"
require "store_model/ext/active_record/discriminated_store_model/synchronizer"
require "store_model/ext/active_record/discriminated_store_model/mutation_tracker"

module StoreModel
  # ActiveRecord::Base macro for resolving a StoreModel class from a sibling column.
  module DiscriminatedStoreModel
    Spec = Struct.new(:discriminator, :default, :resolver, keyword_init: true)

    def self.canonical_attribute_name(klass, attr_name)
      name = attr_name.to_s
      klass.attribute_aliases.fetch(name, name)
    end

    def self.original_attribute_of(attribute)
      attribute.send(:original_attribute)
    end

    # Hooks attribute reads, inspection, serialization, dirty tracking, and
    # persistence for discriminated StoreModel columns.
    module Accessors
      extend ActiveSupport::Concern

      included do
        class_attribute :_discriminated_store_models,
                        instance_accessor: false,
                        instance_predicate: false,
                        default: {}
      end

      def _read_attribute(attr_name, &block)
        if (spec = self.class._discriminated_store_models[attr_name])
          return Synchronizer.read_frozen(self, @attributes, attr_name, spec) { super } if @attributes.frozen?

          Synchronizer.sync(self, @attributes, attr_name, spec)
        end

        super
      end

      def read_attribute(attr_name, &block)
        key = DiscriminatedStoreModel.canonical_attribute_name(self.class, attr_name)
        if (spec = self.class._discriminated_store_models[key])
          return Synchronizer.read_frozen(self, @attributes, key, spec) { super } if @attributes.frozen?

          Synchronizer.sync(self, @attributes, key, spec)
        end

        super
      end

      def attribute_for_inspect(attr_name)
        super
      rescue ActiveModel::MissingAttributeError, StoreModel::Types::ExpandWrapperError
        key = DiscriminatedStoreModel.canonical_attribute_name(self.class, attr_name)
        raise unless _discriminated_initialized?(key)

        format_for_inspect(key, @attributes.fetch_value(key))
      end

      def read_attribute_for_serialization(attr_name)
        super
      rescue ActiveModel::MissingAttributeError, StoreModel::Types::ExpandWrapperError
        key = DiscriminatedStoreModel.canonical_attribute_name(self.class, attr_name)
        raise unless _discriminated_initialized?(key)

        @attributes.fetch_value(key)
      end

      def read_attribute_for_validation(attr_name)
        super
      rescue ActiveModel::MissingAttributeError, StoreModel::Types::ExpandWrapperError
        key = DiscriminatedStoreModel.canonical_attribute_name(self.class, attr_name)
        raise unless _discriminated_initialized?(key)

        value = @attributes.fetch_value(key)
        value.is_a?(StoreModel::Model) ? value.as_json : value
      end

      def update_columns(attributes)
        _reset_discriminated_types_for_direct_write(attributes)
        super
      end

      def reload(*)
        super.tap { _clear_discriminated_caches }
      end

      private

      def init_internals
        super
        _clear_discriminated_caches
      end

      def initialize_dup(other)
        super
        _clear_discriminated_caches
      end

      def initialize_clone(other)
        super
        _clear_discriminated_caches
      end

      def _clear_discriminated_caches
        @_discriminated_store_model_cache = nil
        @_discriminated_frozen_attributes = nil
      end

      def _reset_discriminated_types_for_direct_write(attributes)
        return if new_record? || destroyed? || readonly? || @attributes.frozen?

        attributes.each_key { |key| _reset_discriminated_type(key) }
      end

      def _reset_discriminated_type(key)
        canonical = DiscriminatedStoreModel.canonical_attribute_name(self.class, key)
        return unless self.class._discriminated_store_models.key?(canonical)
        return if self.class.readonly_attribute?(canonical)

        current = @attributes[canonical]
        @attributes[canonical] = current.with_type(type_for_attribute(canonical)) if current.initialized?
      end

      def mutations_from_database
        @mutations_from_database ||= defined?(@attributes) ? MutationTracker.new(@attributes, self) : super
      end

      def attributes_with_values(attribute_names)
        specs = self.class._discriminated_store_models
        attribute_names.each do |attr_name|
          spec = specs[attr_name]
          Synchronizer.sync(self, @attributes, attr_name, spec, preserve_baseline: true) if spec
        end

        super
      end

      def _discriminated_initialized?(key)
        self.class._discriminated_store_models.key?(key) && @attributes[key].initialized?
      end

      def _current_attributes?(attrs)
        defined?(@attributes) && @attributes.equal?(attrs)
      end
    end

    # Declares a JSON attribute whose StoreModel::Model class is resolved dynamically
    # from another column or method on the record.
    #
    # @param name [Symbol, String] JSON attribute name
    # @param discriminator [Symbol, String] column or method name supplying the discriminator value
    # @param default [Class, nil] fallback StoreModel::Model class when discriminator is blank or unresolved
    # @yieldparam value [Object] non-blank discriminator value (including boolean `false`)
    # @yieldreturn [Class, nil] StoreModel::Model class to cast into, or nil
    def store_model(name, discriminator:, default: nil, &resolver)
      raise ArgumentError, "block is required" unless block_given?

      Synchronizer.validate_model_class!(default) unless default.nil?

      attr_name = name.to_s
      include Accessors unless self < Accessors
      attribute name, StoreModel::Types::DiscriminatedJson.new unless _discriminated_store_models.key?(attr_name)
      self._discriminated_store_models = _discriminated_store_models.merge(
        attr_name => Spec.new(discriminator: discriminator.to_s, default: default, resolver: resolver)
      )
    end
  end
end
