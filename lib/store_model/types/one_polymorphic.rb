# frozen_string_literal: true

require "active_model"

module StoreModel
  module Types
    # Implements ActiveModel::Type::Value type for handling an instance of StoreModel::Model
    class OnePolymorphic < OneBase
      include PolymorphicHelper

      # Initializes type for model class
      #
      # @param model_wrapper [Proc] class to handle
      #
      # @return [StoreModel::Types::OnePolymorphic ]
      def initialize(model_wrapper, union: false)
        @model_wrapper = model_wrapper
        @union = union
        super()
      end

      # Returns type
      #
      # @return [Symbol]
      def type
        :polymorphic
      end

      # Casts +value+ from DB or user to StoreModel::Model instance
      #
      # @param value [Object] a value to cast
      #
      # @return StoreModel::Model
      def cast_value(value) # rubocop:disable Metrics/MethodLength, Metrics/PerceivedComplexity
        return nil if value.nil?
        return nil if @union && value.respond_to?(:empty?) && value.empty?

        if value.is_a?(String)
          decode_and_initialize(value)
        elsif value.class.ancestors.include?(StoreModel::Model)
          value
        elsif value.respond_to?(:to_h) # Hash itself included
          extract_model_klass(value).to_type.cast_value(value.to_h)
        else
          raise_cast_error(value)
        end
      end

      # Converts a value from database input to the appropriate ruby type.
      #
      # @param value [Object] value to deserialize
      #
      # @return [Object] deserialized value
      def deserialize(value)
        case value
        when String then deserialize_model(decode_json(value) { nil })
        when ::Hash then deserialize_model(value)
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
        return super unless value.is_a?(::Hash) || implements_model?(value.class)

        if value.is_a?(StoreModel::Model)
          ActiveSupport::JSON.encode(
            value,
            serialize_unknown_attributes: value.serialize_unknown_attributes?,
            serialize_enums_using_as_json: value.serialize_enums_using_as_json?
          )
        else
          ActiveSupport::JSON.encode(value)
        end
      end

      protected

      # Check if block returns an appropriate class and raise cast error if not
      #
      # @param value [Object] raw data
      #
      # @return [Class] which implements StoreModel::Model
      def extract_model_klass(value)
        model_klass = @model_wrapper.call(value)

        raise_extract_wrapper_error(model_klass) unless implements_model?(model_klass)

        model_klass
      end

      def raise_cast_error(value)
        raise StoreModel::Types::CastError,
              "failed casting #{value.inspect}, only String, " \
              "Hash or instances which implement StoreModel::Model are allowed"
      end

      # rubocop:disable Style/RescueModifier
      def decode_and_initialize(value)
        decoded = ActiveSupport::JSON.decode(value) rescue nil
        return nil if decoded.nil?
        return nil if @union && decoded.respond_to?(:empty?) && decoded.empty?

        extract_model_klass(decoded).to_type.cast_value(decoded)
      end
      # rubocop:enable Style/RescueModifier

      def deserialize_model(value)
        return nil if value.nil?
        return nil if @union && value.respond_to?(:empty?) && value.empty?

        extract_model_klass(value).to_type.deserialize(value)
      end
    end
  end
end
