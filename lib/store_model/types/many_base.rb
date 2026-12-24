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
        when String then decode_and_initialize(value) { value.empty? ? [] : raise_invalid_json_error(value) }
        when Array then ensure_model_class(value)
        when nil then value
        else
          raise_cast_error(value)
        end
      end

      # Converts a value from database input to the appropriate ruby type.
      # A stored string that is not valid JSON is read as an empty array.
      #
      # @param value [Object] value to deserialize
      #
      # @return [Object] deserialized value
      def deserialize(value)
        value.is_a?(String) ? decode_and_initialize(value) { [] } : super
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

      private

      # rubocop:disable Style/RescueModifier
      def decode_and_initialize(array_value)
        decoded = ActiveSupport::JSON.decode(array_value) rescue yield
        decoded.map do |attributes|
          next nil if attributes.nil?

          cast_model_type_value(attributes)
        end
      end
      # rubocop:enable Style/RescueModifier

      def raise_invalid_json_error(value)
        raise StoreModel::Types::CastError, "failed casting #{value.inspect}, it is not valid JSON"
      end
    end
  end
end
