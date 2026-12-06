# frozen_string_literal: true

module StoreModel
  # ActiveRecord::Base macro for resolving a StoreModel class from a sibling column.
  module DiscriminatedStoreModel
    Spec = Struct.new(:discriminator, :default, :resolver, keyword_init: true)

    # Hooks attribute reads, writes, and persistence for discriminated StoreModel columns.
    module Accessors
      extend ActiveSupport::Concern

      included do
        class_attribute :_discriminated_store_models, instance_writer: false, default: {}
        before_save :_sync_discriminated_store_models
      end

      def _read_attribute(attr_name, &block)
        _read_discriminated_attribute(attr_name.to_s) { super }
      end

      def read_attribute(attr_name, &block)
        _read_discriminated_attribute(_resolve_discriminated_key(attr_name)) { super }
      end

      def _write_attribute(attr_name, value)
        super.tap { _reset_discriminated_attribute(attr_name.to_s) }
      end

      def write_attribute(attr_name, value)
        super.tap { _reset_discriminated_attribute(_resolve_discriminated_key(attr_name)) }
      end

      private

      def _resolve_discriminated_key(attr_name)
        name = attr_name.to_s
        self.class.attribute_aliases.fetch(name, name)
      end

      def _read_discriminated_attribute(key, &block)
        spec = self.class._discriminated_store_models[key]
        return yield unless spec

        if @attributes.frozen?
          return DiscriminatedStoreModel.read_frozen_attribute(self, @attributes, key, spec, &block)
        end

        DiscriminatedStoreModel.sync_attribute(self, @attributes, key, spec)
        yield
      end

      def _reset_discriminated_attribute(key)
        return unless self.class._discriminated_store_models.key?(key)

        DiscriminatedStoreModel.reset_attribute(@attributes, key, type_for_attribute(key))
      end

      def _sync_discriminated_store_models
        self.class._discriminated_store_models.each do |attr_name, spec|
          current = @attributes[attr_name]
          next unless current.initialized?
          next unless new_record? || current.came_from_user? || current.changed_in_place?

          DiscriminatedStoreModel.sync_attribute(self, @attributes, attr_name, spec)
        end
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

      DiscriminatedStoreModel.validate_model_class!(default) unless default.nil?

      include Accessors unless self < Accessors
      attribute name, :json
      self._discriminated_store_models = _discriminated_store_models.merge(
        name.to_s => Spec.new(discriminator: discriminator.to_s, default: default, resolver: resolver)
      )
    end

    class << self
      def sync_attribute(record, attributes, attr_name, spec)
        retyped = build_retyped_attribute(record, attributes, attr_name, spec)
        attributes[attr_name] = retyped if retyped
      end

      def read_frozen_attribute(record, attributes, attr_name, spec)
        retyped = build_retyped_attribute(record, attributes, attr_name, spec)
        return yield unless retyped

        value = retyped.value
        record.send(:assign_parent_to_store_model_relation, value) if assign_parent?(record)
        value
      end

      def reset_attribute(attributes, attr_name, default_type)
        current = attributes[attr_name]
        return unless current.initialized? && current.type.is_a?(StoreModel::Types::One)

        attributes[attr_name] = current.with_type(default_type)
      end

      def validate_model_class!(klass)
        return if klass.is_a?(Class) && klass < StoreModel::Model

        raise StoreModel::Types::ExpandWrapperError, "#{klass.inspect} is an invalid model klass"
      end

      private

      def build_retyped_attribute(record, attributes, attr_name, spec)
        current = attributes[attr_name]
        return unless current.initialized?

        klass = resolve_model_class(record, spec)
        return if current_model_class(current) == klass

        retype_attribute(record, current, klass, spec)
      end

      def assign_parent?(record)
        StoreModel.config.enable_parent_assignment && record.respond_to?(:assign_parent_to_store_model_relation, true)
      end

      def resolve_model_class(record, spec)
        resolve_value(record.public_send(spec.discriminator), spec)
      end

      def resolve_value(value, spec)
        return spec.default if value.blank? && value != false

        resolved = spec.resolver.call(value)
        return spec.default if resolved.nil?

        validate_model_class!(resolved)
        resolved
      end

      def current_model_class(attribute)
        attribute.type.model_klass if attribute.type.is_a?(StoreModel::Types::One)
      end

      def retype_attribute(record, current, klass, spec)
        target_type = klass&.to_type || record.type_for_attribute(current.name)
        return current.with_type(target_type) unless current.came_from_user? || current.changed_in_place?

        raw = extract_raw_value(current, klass)
        orig = retype_original(record, current, klass, spec)
        ActiveModel::Attribute.from_user(current.name, raw, target_type, orig)
      end

      def raw_value_for(attribute)
        return attribute.value if attribute.changed_in_place? || (attribute.came_from_user? && attribute.has_been_read?)

        attribute.value_before_type_cast
      end

      def extract_raw_value(attribute, klass)
        raw = raw_value_for(attribute)
        return serialize_model(raw) if raw.is_a?(StoreModel::Model) && !(klass && raw.instance_of?(klass))

        raw
      end

      def retype_original(record, current, klass, spec)
        orig = current.send(:original_attribute)
        return current if orig.nil? && !current.came_from_user?
        return unless orig
        return orig if orig.type.is_a?(StoreModel::Types::One)

        orig_klass = resolve_original_model_class(record, klass, spec)
        return orig unless orig_klass

        orig.with_type(orig_klass.to_type)
      end

      def resolve_original_model_class(record, klass, spec)
        disc = spec.discriminator
        return klass if record.new_record? || !record.has_attribute?(disc) || !record.attribute_changed?(disc)

        resolve_value(record.attribute_was(disc), spec)
      end

      def serialize_model(model)
        model.as_json(
          serialize_unknown_attributes: model.serialize_unknown_attributes?,
          serialize_enums_using_as_json: model.serialize_enums_using_as_json?
        )
      end
    end
  end
end
