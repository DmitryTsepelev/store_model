# frozen_string_literal: true

require "active_record"

module StoreModel
  module Types
    # JSON attribute type for column-discriminated StoreModel attributes.
    # Preserves per-instance StoreModel serialization options during class-level
    # operations such as update_columns, insert_all, upsert_all, and where.
    class DiscriminatedJson < ActiveRecord::Type::Json
      def serialize(value)
        return super unless value.is_a?(StoreModel::Model)

        ActiveSupport::JSON.encode(value, StoreModel::Types.serialization_options(value))
      end
    end
  end
end
