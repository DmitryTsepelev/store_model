# frozen_string_literal: true

module StoreModel
  module DiscriminatedStoreModel
    # Caches the last resolved discriminator value, class, and attribute identity.
    CacheEntry = Struct.new(:discriminator_value, :model_klass, :attribute, :source_attribute, keyword_init: true) do
      def matches_discriminator?(value)
        discriminator_value.eql?(value)
      end

      def fresh_for?(current, disc_value)
        attribute.equal?(current) && matches_discriminator?(disc_value)
      end

      def fresh_frozen_for?(current, disc_value)
        source_attribute.equal?(current) && matches_discriminator?(disc_value)
      end
    end

    # Synchronizes, caches, and retypes a single discriminated attribute on a record.
    class Synchronizer
      include PolymorphicHelper
      include Retyping

      class << self
        include PolymorphicHelper

        def validate_model_class!(klass)
          raise_extract_wrapper_error(klass) unless implements_model?(klass)
        end

        def sync(record, attributes, attr_name, spec, preserve_baseline: false)
          new(record, attributes, attr_name, spec).sync(preserve_baseline: preserve_baseline)
        end

        def read_frozen(record, attributes, attr_name, spec, &block)
          new(record, attributes, attr_name, spec).read_frozen(&block)
        end

        def original_value(record, attributes, attr_name, &block)
          spec = record.class._discriminated_store_models[attr_name]
          new(record, attributes, attr_name, spec).original_value(&block)
        end
      end

      def initialize(record, attributes, attr_name, spec)
        @record = record
        @attributes = attributes
        @attr_name = attr_name
        @spec = spec
      end

      def sync(preserve_baseline: false)
        current = @attributes[@attr_name]
        return unless current.initialized?

        disc_value = @record.public_send(@spec.discriminator)
        entry = cache(:@_discriminated_store_model_cache)[@attr_name]
        if entry&.fresh_for?(current, disc_value)
          return sync_in_place_baseline(current, disc_value, entry.model_klass) if preserve_baseline

          return
        end

        klass = entry&.matches_discriminator?(disc_value) ? entry.model_klass : resolve_value(disc_value)
        apply_retype(current, disc_value, klass, preserve_baseline: preserve_baseline)
      end

      def read_frozen
        current = @attributes[@attr_name]
        return yield unless current.initialized?

        disc_value = @record.public_send(@spec.discriminator)
        entry = cache(:@_discriminated_frozen_attributes)[@attr_name]
        return entry.attribute.value if entry&.fresh_frozen_for?(current, disc_value)

        klass = resolve_value(disc_value)
        retyped = retype_if_needed(current, klass)
        return yield unless retyped

        cache_frozen_attribute(disc_value, klass, retyped, current)
      end

      def original_value
        return yield unless @attributes[@attr_name].initialized?

        sync(preserve_baseline: true)
        current = @attributes[@attr_name]
        return yield if current.came_from_user?

        orig_klass = resolve_original_class(TypeWrapper.current_model_class(current))
        return yield if TypeWrapper.current_model_class(current) == orig_klass

        build_from_database(current, orig_klass).original_value
      end

      private

      def cache(ivar)
        @record.instance_variable_get(ivar) || @record.instance_variable_set(ivar, {})
      end

      def apply_retype(current, disc_value, klass, preserve_baseline:)
        retyped = retype_if_needed(current, klass, preserve_baseline: preserve_baseline)
        @attributes[@attr_name] = retyped if retyped
        store_cache(:@_discriminated_store_model_cache, disc_value, klass, @attributes[@attr_name])
      end

      def sync_in_place_baseline(current, disc_value, klass)
        promoted = promote_in_place_attribute(current, klass)
        return unless promoted

        @attributes[@attr_name] = promoted
        store_cache(:@_discriminated_store_model_cache, disc_value, klass, promoted)
      end

      def store_cache(ivar, disc_value, klass, attribute, source_attribute: nil)
        snapshot = disc_value.is_a?(String) && !disc_value.frozen? ? disc_value.dup : disc_value
        cache(ivar)[@attr_name] = CacheEntry.new(
          discriminator_value: snapshot, model_klass: klass, attribute: attribute, source_attribute: source_attribute
        )
      end

      def cache_frozen_attribute(disc_value, klass, retyped, source_attribute)
        store_cache(:@_discriminated_frozen_attributes, disc_value, klass, retyped, source_attribute: source_attribute)
        value = retyped.value
        if defined?(StoreModel::Base) && @record.is_a?(StoreModel::Base)
          @record.send(:assign_parent_to_store_model_relation, value)
        end
        value
      end

      def resolve_value(value)
        return @spec.default if value.blank? && value != false

        resolved = @spec.resolver.call(value)
        return @spec.default if resolved.nil?

        self.class.validate_model_class!(resolved)
        resolved
      end
    end
  end
end
