# StoreModel [![Gem Version](https://badge.fury.io/rb/store_model.svg)](https://rubygems.org/gems/store_model) ![](https://ruby-gem-downloads-badge.herokuapp.com/store_model?type=total)

**StoreModel** gem allows you to wrap JSON-backed DB columns with ActiveModel-like classes.

- 💪 **Powered with [Attributes API](https://api.rubyonrails.org/classes/ActiveRecord/Attributes/ClassMethods.html)**. You can use a number of familiar types or write your own
- 🔧 **Works like ActiveModel**. Validations, enums and nested attributes work very similar to APIs provided by Rails
- 1️⃣ **Follows single responsibility principle**. Keep the logic around the data stored in a JSON column separated from the model
- 👷‍♂️ **Born in production**.

```ruby
class Configuration
  include StoreModel::Model

  attribute :model, :string
  enum :status, %i[active archived], default: :active

  validates :model, :status, presence: true
end

class Product < ApplicationRecord
  attribute :configuration, Configuration.to_type
end
```

## Professional Support

Working on a complex Rails application and need an experienced eye?
I'm available for consulting — [get in touch](https://dmitrytsepelev.dev/consulting).

## Why should I wrap my JSON columns?

Imagine that you have a model `Product` with a `jsonb` column called `configuration`. This is how you likely gonna work with this column:

```ruby
product = Product.find(params[:id])
if product.configuration["model"] == "spaceship"
  product.configuration["color"] = "red"
end
product.save
```

This approach works fine when you don't have a lot of keys with logic around them and just read the data. However, when you start working with that data more intensively–you may find the code a bit verbose and error-prone.

For instance, try to find a way to validate `:model` value to be required. Despite of the fact, that you'll have to write this validation by hand, it violates the single-responsibility principle: why parent model (`Product`) should know about the logic related to a child (`Configuration`)?

> 📖 Read more about the motivation in the [Wrapping JSON-based ActiveRecord attributes with classes](https://evilmartians.com/chronicles/wrapping-json-based-active-record-attributes-with-classes) post

## Getting started

Start with creating a class for representing the hash as an object:

```ruby
class Configuration
  include StoreModel::Model

  attribute :model, :string
  attribute :color, :string
end
```

Attributes should be defined using [Rails Attributes API](https://api.rubyonrails.org/classes/ActiveRecord/Attributes/ClassMethods.html). There is a number of types available out of the box, and you can always extend the type system.

Register the field in the ActiveRecord model class:

```ruby
class Product < ApplicationRecord
  attribute :configuration, Configuration.to_type
end
```

When you're done, the initial snippet could be rewritten in the following way:

```ruby
product = Product.find(params[:id])
if product.configuration.model == "spaceship"
  product.configuration.color = "red"
end
product.save
```

_Usage note: Rails and assigning Arrays/Hashes to records_

- Assigned attributes must be a String, Hash, Array of Hashes, or StoreModel. For example, if the attributes are coming from a controller, be sure to convert any ActionController::Parameters as needed.
- Any changes made to a StoreModel instance requires the attribute be flagged as dirty, either by reassignment (`self.my_stored_models = my_stored_models.map(&:as_json)`) or by `will_change!` (`self.my_stored_models_will_change!`)
- Mixing `StoreModel::NestedAttributes` into your model will allow you to use `accepts_nested_attributes_for` in the same way as ActiveRecord.

```ruby
class Supplier < ActiveRecord::Base
  include StoreModel::NestedAttributes

  has_many :bicycles, dependent: :destroy

  attribute :products, Product.to_array_type

  accepts_nested_attributes_for :bicycles, :products, allow_destroy: true
end
```

This will allow the form builders to work their magic:

```erb
<%= form_with model: @supplier do |form| %>
  <%= form.fields_for :products do |product_fields| %>
    <%= product_fields.text_field :name %>
  <% end %>
<% end %>
```

Resulting in:
```html
<input type="text" name="supplier[products_attributes][0][name]" id="supplier_products_attributes_0_name">
```

In the controller:
```ruby
def create
  @supplier = Supplier.from_value(supplier_params)
  @supplier.save
end

private

def supplier_params
  params.require(:supplier).permit(products_attributes: [:name])
end
```

### ActiveAdmin Integration

If you're using [ActiveAdmin](https://activeadmin.info/), enable compatibility mode to make the `has_many` form helper work with StoreModel attributes:

```ruby
# config/initializers/store_model.rb
StoreModel.config.active_admin_compatibility = true
```

Example usage:

```ruby
# app/models/supplier.rb
class Supplier
  include StoreModel::Model

  attribute :title, :string
  attribute :address, :string
end

# app/models/product.rb
class Product < ApplicationRecord
  include StoreModel::NestedAttributes

  attribute :suppliers, Supplier.to_array_type
  accepts_nested_attributes_for :suppliers, allow_destroy: true
end

# app/admin/products.rb
ActiveAdmin.register Product do
  permit_params suppliers_attributes: [:title, :address, :_destroy]

  form do |f|
    f.has_many :suppliers, allow_destroy: true do |s|
      s.input :title
      s.input :address
    end
    f.actions
  end
end
```

## Documentation

1. [Installation](./docs/installation.md)
2. `StoreModel::Model` API:
  * [Instantiation](./docs/instantiation.md)
  * [Validations](./docs/validations.md)
  * [Enums](./docs/enums.md)
  * [Nested models](./docs/nested_models.md)
  * [Unknown attributes](./docs/unknown_attributes.md)
  * [Empty attributes](./docs/empty_attributes.md)
3. [Array of stored models](./docs/array_of_stored_models.md)
4. [Hash of stored models](./docs/hash_of_stored_models.md)
5. [One of](./docs/one_of.md)
6. [Discriminating by another column](./docs/discriminated_by_column.md)
7. [Alternatives](./docs/alternatives.md)
8. [Defining custom types](./docs/defining_custom_types.md)
9. [Disabling Parent Tracking](./docs/enable_parent_assignment.md)

## Credits

Initially sponsored by [Evil Martians](http://evilmartians.com).

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
