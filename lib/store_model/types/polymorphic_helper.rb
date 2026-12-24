# frozen_string_literal: true

# Shared methods for polymorphic classes
module PolymorphicHelper
  def raise_extract_wrapper_error(invalid_klass)
    raise StoreModel::Types::ExpandWrapperError,
          "#{invalid_klass.inspect} is an invalid model klass"
  end

  def implements_model?(klass)
    klass.is_a?(Class) && !!(klass < StoreModel::Model)
  end
end
