# frozen_string_literal: true

require "active_model"

module StoreModel
  module Types
    # Base type for StoreModel::Model
    class Base < ActiveModel::Type::Value
      attr_reader :model_klass

      # Returns type
      #
      # @return [Symbol]
      def type
        raise NotImplementedError
      end

      protected

      def raise_cast_error(_value)
        raise NotImplementedError
      end

      def raise_invalid_json_error(value)
        raise StoreModel::Types::CastError, "failed casting #{value.inspect}, it is not valid JSON"
      end

      # Returns the result of the block when +value+ is not valid JSON
      def decode_json(value)
        ActiveSupport::JSON.decode(value)
      rescue StandardError
        yield
      end
    end
  end
end
