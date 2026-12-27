# frozen_string_literal: true

require "active_model"

module StoreModel
  module Types
    # Implements ActiveModel::Type::Value type for handling an instance of StoreModel::Model
    class One < OneBase
      # Initializes type for model class
      #
      # @param model_klass [StoreModel::Model] model class to handle
      #
      # @return [StoreModel::Types::One]
      def initialize(model_klass)
        @model_klass = model_klass
        super()
      end

      # Returns type
      #
      # @return [Symbol]
      def type
        :json
      end

      # Casts +value+ from DB or user to StoreModel::Model instance
      #
      # @param value [Object] a value to cast
      #
      # @return StoreModel::Model
      def cast_value(value)
        return nil if value.nil?

        if value.is_a?(String)
          decode_and_initialize(value)
        elsif value.is_a?(@model_klass)
          value
        elsif value.respond_to?(:to_h) # Hash itself included
          model_instance(value.to_h)
        else
          raise_cast_error(value)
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
        when @model_klass
          ActiveSupport::JSON.encode(value, StoreModel::Types.serialization_options(value))
        when ::Hash
          ActiveSupport::JSON.encode(value)
        else
          super
        end
      end

      # Converts a value from database input to the appropriate ruby type.
      #
      # @param value [String] value to deserialize
      #
      # @return [Object] deserialized value

      # rubocop:disable Style/RescueModifier
      def deserialize(value)
        case value
        when String
          payload = ActiveSupport::JSON.decode(value) rescue {}
          model_instance(deserialize_by_types(payload)) unless payload.nil?
        when ::Hash
          model_instance(deserialize_by_types(value))
        else
          super
        end
      end
      # rubocop:enable Style/RescueModifier

      private

      def raise_cast_error(value)
        raise StoreModel::Types::CastError,
              "failed casting #{value.inspect}, only String, " \
              "Hash or #{@model_klass.name} instances are allowed"
      end

      def model_instance(value)
        StoreModel::UnknownAttributeAssignment.collect { @model_klass.new(value) }
      end

      def deserialize_by_types(hash)
        @model_klass.attribute_types.each.with_object(hash.dup) do |(key, type), value|
          value[key] = deserialize_attribute(type, hash[key]) if hash.key?(key)
        end
      end

      def deserialize_attribute(type, value)
        return type.cast(value) if deserializes_with_to_i?(type)

        type.deserialize(value)
      end

      def deserializes_with_to_i?(type)
        type.method(:deserialize).owner == ActiveModel::Type::Integer
      end
    end
  end
end
