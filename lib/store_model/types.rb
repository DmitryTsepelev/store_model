# frozen_string_literal: true

require "store_model/types/polymorphic_helper"
require "store_model/types/base"

require "store_model/types/one_base"
require "store_model/types/one"
require "store_model/types/one_polymorphic"

require "store_model/types/many_base"
require "store_model/types/many"
require "store_model/types/many_polymorphic"

require "store_model/types/hash_base"
require "store_model/types/hash"
require "store_model/types/hash_polymorphic"

require "store_model/types/enum_type"

require "store_model/types/one_of"

require "store_model/types/raw_json"

module StoreModel
  # Contains all custom types.
  module Types
    class CastError < StandardError; end
    class ExpandWrapperError < StandardError; end

    def self.serialization_options(model)
      {
        serialize_unknown_attributes: model.serialize_unknown_attributes?,
        serialize_enums_using_as_json: model.serialize_enums_using_as_json?
      }
    end
  end
end
