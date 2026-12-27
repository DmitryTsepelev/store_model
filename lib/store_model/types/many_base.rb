# frozen_string_literal: true

require "active_model"

module StoreModel
  module Types
    # Implements type for handling an array of StoreModel::Model
    class ManyBase < Base
      # Casts +value+ from DB or user to StoreModel::Model instance
      #
      # @param value [Object] a value to cast
      #
      # @return StoreModel::Model
      def cast_value(value)
        case value
        when String then decode_and_initialize(value)
        when Array then ensure_model_class(value)
        when nil then value
        else
          raise_cast_error(value)
        end
      end

      # Converts a value from database input to the appropriate ruby type.
      # A stored value that is not a JSON array is read as an empty array,
      # also when it belongs to an attribute nested in one of the models.
      #
      # @param value [Object] value to deserialize
      #
      # @return [Object] deserialized value
      def deserialize(value)
        case value
        when String then deserialize_models(decode_json(value) { [] })
        when Array, ::Hash, Numeric, true, false then deserialize_models(value)
        else super
        end
      end

      # Casts a value from the ruby type to a type that the database knows how
      # to understand.
      #
      # @param value [Object] value to serialize
      #
      # @return [String] serialized value
      def serialize(value)
        case value
        when Array
          return ActiveSupport::JSON.encode(value) if value.empty? || value.any? { |v| !v.is_a?(StoreModel::Model) }

          ActiveSupport::JSON.encode(value,
                                     serialize_unknown_attributes: value.first.serialize_unknown_attributes?,
                                     serialize_enums_using_as_json: value.first.serialize_enums_using_as_json?)
        else
          super
        end
      end

      # Determines whether the mutable value has been modified since it was read
      #
      # @param raw_old_value [Object] old value
      # @param new_value [Object] new value
      #
      # @return [Boolean]
      def changed_in_place?(raw_old_value, new_value)
        deserialize(raw_old_value) != new_value
      end

      protected

      def ensure_model_class(_array)
        raise NotImplementedError
      end

      def cast_model_type_value(_value)
        raise NotImplementedError
      end

      def deserialize_model_type_value(_value)
        raise NotImplementedError
      end

      private

      def decode_and_initialize(array_value)
        return [] if array_value.blank?

        decoded = decode_json(array_value) { raise_invalid_json_error(array_value) }
        return [] if decoded.nil?

        raise_invalid_json_error(array_value, "a JSON array") unless decoded.is_a?(Array)

        decoded.map do |attributes|
          next nil if attributes.nil?

          cast_model_type_value(attributes)
        end
      end

      def deserialize_models(array)
        return [] unless array.is_a?(Array)

        array.map do |attributes|
          next nil if attributes.nil?

          deserialize_model_type_value(attributes)
        end
      end
    end
  end
end
