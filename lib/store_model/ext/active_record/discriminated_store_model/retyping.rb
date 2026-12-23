# frozen_string_literal: true

module StoreModel
  module DiscriminatedStoreModel
    # Retypes ActiveModel::Attribute instances and their original baselines when
    # the resolved StoreModel class changes or differs from the baseline.
    module Retyping
      private

      def retype_if_needed(current, klass, preserve_baseline: false)
        target_type = TypeWrapper.target_type(@record, current.name, klass)
        if TypeWrapper.current_model_class(current) == klass
          return retype_unchanged_class(current, klass, preserve_baseline: preserve_baseline)
        end

        retype_attribute(current, klass, target_type)
      end

      def retype_unchanged_class(current, klass, preserve_baseline:)
        return retype_original_only(current, klass) if current.came_from_user?
        return promote_in_place_attribute(current, klass) if preserve_baseline

        nil
      end

      def promote_in_place_attribute(current, klass)
        return unless !current.came_from_user? && current.changed_in_place?

        orig_klass = resolve_original_class(klass)
        return if orig_klass == klass

        orig = build_from_database(current, orig_klass)
        ActiveModel::Attribute.from_user(current.name, current.value, current.type, orig)
      end

      def retype_original_only(current, klass)
        orig = DiscriminatedStoreModel.original_attribute_of(current)
        return unless orig

        retyped_orig = retype_original_attribute(orig, klass)
        return if retyped_orig.equal?(orig)

        ActiveModel::Attribute.from_user(current.name, raw_value_for(current), current.type, retyped_orig)
      end

      def retype_attribute(current, klass, target_type)
        return current.with_type(target_type) unless current.came_from_user? || current.changed_in_place?

        raw = extract_raw_value(current, klass)
        orig = retype_original(current, klass)
        ActiveModel::Attribute.from_user(current.name, raw, target_type, orig)
      end

      def raw_value_for(attribute)
        return attribute.value if attribute.changed_in_place? || (attribute.came_from_user? && attribute.has_been_read?)

        attribute.value_before_type_cast
      end

      def extract_raw_value(attribute, klass)
        raw = raw_value_for(attribute)
        return raw unless raw.is_a?(StoreModel::Model)
        return raw if klass && raw.is_a?(klass) && !recasting_from_subclass?(attribute, klass)

        serialize_model(raw)
      end

      def recasting_from_subclass?(attribute, target_klass)
        prev_klass = TypeWrapper.current_model_class(attribute)
        prev_klass && prev_klass < target_klass
      end

      def retype_original(current, klass)
        orig = DiscriminatedStoreModel.original_attribute_of(current)
        return build_from_database(current, resolve_original_class(klass)) if orig.nil? && !current.came_from_user?
        return unless orig

        retype_original_attribute(orig, klass)
      end

      def retype_original_attribute(orig, klass)
        orig_klass = resolve_original_class(klass)
        return orig if TypeWrapper.current_model_class(orig) == orig_klass

        orig.with_type(TypeWrapper.target_type(@record, orig.name, orig_klass))
      end

      def build_from_database(attribute, klass)
        ActiveModel::Attribute.from_database(
          attribute.name,
          attribute.value_before_type_cast,
          TypeWrapper.target_type(@record, attribute.name, klass)
        )
      end

      def resolve_original_class(klass)
        OriginalClassResolver.resolve(@record, @attributes, klass, @spec) { |value| resolve_value(value) }
      end

      def serialize_model(model)
        model.as_json(StoreModel::Types.serialization_options(model))
      end
    end
  end
end
