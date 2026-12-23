## Discriminating by another column

When the `StoreModel::Model` class for a JSON column depends on another column (or method) on the ActiveRecord model, use the `store_model` macro:

```ruby
class AppleMetadata
  include StoreModel::Model

  attribute :claim_token, :string
  validates :claim_token, presence: true
end

class SpotifyMetadata
  include StoreModel::Model

  attribute :import_id, :string
  validates :import_id, presence: true
end

class PlatformLink < ApplicationRecord
  store_model :metadata, discriminator: :platform do |platform|
    { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[platform]
  end

  validates :metadata, store_model: true
end
```

The block receives the value of `public_send(discriminator)` and returns a `StoreModel::Model` class (or `nil`). Resolution happens on read, so attribute assignment order does not matter:

```ruby
link = PlatformLink.new(metadata: { claim_token: "abc" }, platform: "apple")
link.metadata # => #<AppleMetadata claim_token: "abc">
```

### Blank and unknown discriminators

When the discriminator is blank (other than `false`) or the block returns `nil`, pass `default:` to fall back to a `StoreModel::Model` class:

```ruby
class PlatformLink < ApplicationRecord
  store_model :metadata, discriminator: :platform, default: BaseMetadata do |platform|
    "Metadata::#{platform.to_s.camelize}".safe_constantize
  end
end
```

If `default:` is omitted, the attribute stays a plain `Hash`. When `validates ..., store_model: true` is declared, unresolved plain-`Hash` values (and invalid resolver return values) add an `:invalid` error on the attribute; pass a conditional option such as `if: -> { platform.present? }` (or `if: -> { metadata.is_a?(StoreModel::Model) }`) if you want to skip validation when the discriminator is blank or unknown.

### Changing the discriminator

If the discriminator changes after the JSON column has already been read, the next read re-casts the data into the newly resolved class. Attributes that do not exist on the new class are preserved in `unknown_attributes`:

```ruby
link = PlatformLink.create!(platform: "apple", metadata: { claim_token: "abc" })
link.platform = "spotify"

link.metadata                    # => #<SpotifyMetadata import_id: nil>
link.metadata.unknown_attributes # => { "claim_token" => "abc" }
```

### Notes

- `type_for_attribute(:metadata)` continues to return a JSON type (`StoreModel::Types::DiscriminatedJson`, a subclass of `ActiveRecord::Type::Json`) rather than the dynamically resolved `StoreModel::Types::One` type.
- StoreModel features that inspect `attribute_types` at the class level — including `accepts_nested_attributes_for` and ActiveAdmin compatibility — do not work with attributes declared via the `store_model` macro.
- ActiveRecord `encrypts` and `normalizes` wrappers declared after `store_model` are preserved; unsupported type decorators such as `store_attribute`'s `TypedStore` raise `ArgumentError`.
- Only single-model attributes are currently supported.
