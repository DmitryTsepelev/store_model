# frozen_string_literal: true

module StoreModel
  module DiscriminatedStoreModel
    # Handles unwrapping and re-wrapping Rails attribute type decorators
    # (such as ActiveRecord::Encryption::EncryptedAttributeType and
    # NormalizedValueType) around dynamically resolved StoreModel types.
    module TypeWrapper
      module_function

      def target_type(record, attr_name, klass)
        declared_type = record.type_for_attribute(attr_name)
        validate_declared_type!(declared_type, attr_name)
        return declared_type if klass.nil?

        wrap(declared_type, klass.to_type)
      end

      def current_model_class(attribute)
        inner = unwrap(attribute.type)
        inner.model_klass if inner.is_a?(StoreModel::Types::One)
      end

      def validate_declared_type!(declared_type, attr_name)
        return if unwrap(declared_type).is_a?(StoreModel::Types::DiscriminatedJson)

        raise ArgumentError,
              "store_model attribute #{attr_name.inspect} is wrapped in unsupported type #{declared_type.class}"
      end

      def unwrap(type)
        type = type.cast_type while wrappable_type?(type)
        type
      end

      def wrap(declared_type, inner_type)
        if encrypted_type?(declared_type)
          rebuild_encrypted_type(declared_type, wrap(declared_type.cast_type, inner_type))
        elsif normalized_type?(declared_type)
          rebuild_normalized_type(declared_type, wrap(declared_type.cast_type, inner_type))
        else
          inner_type
        end
      end

      def wrappable_type?(type)
        encrypted_type?(type) || normalized_type?(type)
      end

      def encrypted_type?(type)
        defined?(ActiveRecord::Encryption::EncryptedAttributeType) &&
          type.is_a?(ActiveRecord::Encryption::EncryptedAttributeType)
      end

      def normalized_type?(type)
        (defined?(ActiveModel::Attributes::Normalization::NormalizedValueType) &&
          type.is_a?(ActiveModel::Attributes::Normalization::NormalizedValueType)) ||
          (defined?(ActiveRecord::Normalization::NormalizedValueType) &&
            type.is_a?(ActiveRecord::Normalization::NormalizedValueType))
      end

      def rebuild_encrypted_type(type, inner_type)
        kwargs = {
          scheme: type.scheme,
          cast_type: inner_type,
          previous_type: type.instance_variable_get(:@previous_type)
        }
        kwargs[:default] = type.instance_variable_get(:@default) if type.instance_variable_defined?(:@default)
        type.class.new(**kwargs)
      end

      def rebuild_normalized_type(type, inner_type)
        type.class.new(
          cast_type: inner_type,
          normalizer: type.normalizer,
          normalize_nil: type.normalize_nil?
        )
      end
    end
  end
end
