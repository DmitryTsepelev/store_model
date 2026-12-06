# frozen_string_literal: true

require "spec_helper"

RSpec.describe StoreModel::DiscriminatedStoreModel do
  before do
    stub_const("AppleMetadata", Class.new do
      include StoreModel::Model

      attribute :claim_token, :string
      validates :claim_token, presence: true
    end)

    stub_const("SpotifyMetadata", Class.new do
      include StoreModel::Model

      attribute :import_id, :string
      validates :import_id, presence: true
    end)

    stub_const("FallbackMetadata", Class.new do
      include StoreModel::Model

      attribute :note, :string
      validates :note, presence: true
    end)
  end

  let(:product_class) do
    build_custom_product_class do
      store_model :configuration, discriminator: :name do |name|
        { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[name]
      end

      validates :configuration, store_model: true
    end
  end

  let(:product_class_with_default) do
    build_custom_product_class do
      store_model :configuration, discriminator: :name, default: FallbackMetadata do |name|
        { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[name]
      end

      validates :configuration, store_model: true
    end
  end

  describe "class resolution and persistence" do
    it "casts to the resolved model class, persists, reloads, and tracks parent" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "abc" })
      reloaded = product_class.find(product.id)

      expect(reloaded.configuration).to be_a(AppleMetadata)
      expect(reloaded.configuration.claim_token).to eq("abc")
      expect(reloaded.changed?).to be(false)

      expected_parent = StoreModel.config.enable_parent_assignment ? reloaded : nil
      expect(reloaded.configuration.parent).to eq(expected_parent)
    end

    it "does not depend on attribute assignment order" do
      product = product_class.new(configuration: { claim_token: "xyz" }, name: "apple")

      expect(product.configuration).to be_a(AppleMetadata)
      expect(product.configuration.claim_token).to eq("xyz")
    end

    it "accepts a StoreModel instance directly and persists it" do
      spotify = SpotifyMetadata.new(import_id: "i1")
      product = product_class.create!(name: "spotify", configuration: spotify)

      reloaded = product_class.find(product.id)
      expect(reloaded.configuration).to be_a(SpotifyMetadata)
      expect(reloaded.configuration.import_id).to eq("i1")
    end

    it "preserves the assigned StoreModel instance on read when it matches the resolved class" do
      spotify = SpotifyMetadata.new(import_id: "i1")
      product = product_class.new(name: "spotify", configuration: spotify)

      expect(product.configuration).to be(spotify)
    end

    it "casts a JSON string" do
      product = product_class.new(name: "apple", configuration: '{"claim_token":"str"}')

      expect(product.configuration).to be_a(AppleMetadata)
      expect(product.configuration.claim_token).to eq("str")
    end

    it "reuses the cast instance across repeated reads" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "abc" })
      reloaded = product_class.find(product.id)

      expect(reloaded.configuration).to be(reloaded.configuration)
    end

    it "supports a non-column instance method as discriminator" do
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :normalized_name do |name|
          { "apple" => AppleMetadata }[name]
        end

        define_method(:normalized_name) { name&.downcase }
      end

      product = klass.new(name: "APPLE", configuration: { claim_token: "abc" })
      expect(product.configuration).to be_a(AppleMetadata)
      expect(product.configuration.claim_token).to eq("abc")
    end

    it "supports string names for attribute and discriminator" do
      klass = build_custom_product_class do
        store_model "configuration", discriminator: "name" do |name|
          { "apple" => AppleMetadata }[name]
        end
      end

      product = klass.new(name: "apple", configuration: { claim_token: "abc" })
      expect(product.configuration).to be_a(AppleMetadata)
    end

    it "supports multiple store_model declarations on the same model" do
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata }[name]
        end

        store_model :settings, discriminator: :name do |name|
          { "apple" => SpotifyMetadata }[name]
        end
      end

      product = klass.new(name: "apple", configuration: { claim_token: "c1" }, settings: { import_id: "i1" })
      expect(product.configuration).to be_a(AppleMetadata)
      expect(product.settings).to be_a(SpotifyMetadata)
      expect(product.configuration.claim_token).to eq("c1")
      expect(product.settings.import_id).to eq("i1")
    end

    it "supports boolean false and integer 0 discriminators" do
      bool_class = build_custom_product_class do
        store_model :configuration, discriminator: :premium? do |premium|
          premium ? AppleMetadata : SpotifyMetadata
        end

        define_method(:premium?) { name == "premium" }
      end

      int_class = build_custom_product_class do
        store_model :configuration, discriminator: :tier do |tier|
          { 0 => SpotifyMetadata, 1 => AppleMetadata }[tier]
        end

        define_method(:tier) { name.to_i }
      end

      expect(bool_class.new(name: "free", configuration: { import_id: "i1" }).configuration).to be_a(SpotifyMetadata)
      expect(int_class.new(name: "0", configuration: { import_id: "i1" }).configuration).to be_a(SpotifyMetadata)
    end
  end

  describe "saving without reading the attribute first" do
    before do
      stub_const("TypedMetadata", Class.new do
        include StoreModel::Model

        attribute :claim_token, :string
        attribute :count, :integer
        attribute :role, :string, default: "member"
        enum :status, %i[active archived], default: :active
      end)
    end

    let(:unvalidated_class) do
      build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => TypedMetadata, "spotify" => SpotifyMetadata }[name]
        end
      end
    end

    it "casts and serializes a JSON string without double-encoding" do
      product = unvalidated_class.create!(name: "apple", configuration: '{"claim_token":"str"}')
      reloaded = unvalidated_class.find(product.id)

      expect(reloaded.configuration).to be_a(TypedMetadata)
      expect(reloaded.configuration.claim_token).to eq("str")
    end

    it "casts an empty string to nil on save" do
      product = unvalidated_class.create!(name: "apple", configuration: "")
      reloaded = unvalidated_class.find(product.id)

      expect(reloaded.configuration).to be_nil
    end

    it "casts JSON strings on update! after a prior read" do
      product = unvalidated_class.create!(name: "apple", configuration: { claim_token: "old" })
      expect(product.configuration).to be_a(TypedMetadata)

      product.update!(name: "spotify", configuration: '{"import_id":"from_json"}')
      reloaded = unvalidated_class.find(product.id)

      expect(reloaded.configuration).to be_a(SpotifyMetadata)
      expect(reloaded.configuration.import_id).to eq("from_json")
    end

    it "casts hash values and applies StoreModel defaults on save" do
      product = unvalidated_class.create!(name: "apple", configuration: { count: "42" })
      raw = ActiveRecord::Base.connection.select_value(
        "SELECT configuration FROM products WHERE id = #{product.id}"
      )

      expect(ActiveSupport::JSON.decode(raw)).to include("count" => 42, "role" => "member")
    end

    it "preserves unknown_attributes when serialize_unknown_attributes is globally false" do
      StoreModel.config.serialize_unknown_attributes = false

      model = TypedMetadata.new(claim_token: "a")
      model.unknown_attributes["keep_me"] = "yes"

      product = unvalidated_class.create!(name: "apple", configuration: model)
      reloaded = unvalidated_class.find(product.id)

      expect(reloaded.configuration.unknown_attributes).to eq("keep_me" => "yes")
    end

    it "respects per-instance serialize_enums_using_as_json on save" do
      model = TypedMetadata.new(claim_token: "a", status: :archived)
      model.serialize_enums_using_as_json = false

      product = unvalidated_class.create!(name: "apple", configuration: model)
      raw = ActiveRecord::Base.connection.select_value(
        "SELECT configuration FROM products WHERE id = #{product.id}"
      )

      expect(ActiveSupport::JSON.decode(raw)["status"]).to eq(1)
    end
  end

  describe "dirty tracking and reload" do
    it "tracks in-place mutations and persists them on save!" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = product_class.find(product.id)

      reloaded.configuration.claim_token = "xyz"

      expect(reloaded.changed?).to be(true)
      expect(reloaded.changes.keys).to eq(["configuration"])

      reloaded.save!
      expect(reloaded.changed?).to be(false)
      expect(product_class.find(product.id).configuration.claim_token).to eq("xyz")
    end

    it "discards in-memory mutations on reload" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "old" })
      product.configuration.claim_token = "mutated"

      product.reload

      expect(product.configuration).to be_a(AppleMetadata)
      expect(product.configuration.claim_token).to eq("old")
      expect(product.changed?).to be(false)
    end

    it "does not mark a loaded record dirty when assigning identical hash attributes" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = product_class.find(product.id)

      reloaded.assign_attributes(name: "apple", configuration: { claim_token: "old" })
      expect(reloaded.configuration).to be_a(AppleMetadata)
      expect(reloaded.changed?).to be(false)
      expect(reloaded.changes).to eq({})
      expect(reloaded.configuration_was).to eq(AppleMetadata.new(claim_token: "old"))
    end

    it "does not mark a loaded record dirty when reassigning an equal StoreModel after a prior read" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = product_class.find(product.id)

      expect(reloaded.configuration).to be_a(AppleMetadata)

      reloaded.configuration = AppleMetadata.new(claim_token: "old")
      expect(reloaded.configuration).to be_a(AppleMetadata)
      expect(reloaded.changed?).to be(false)
      expect(reloaded.configuration_was).to eq(AppleMetadata.new(claim_token: "old"))
    end

    it "reports the original StoreModel class in *_was when discriminator and value both change" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = product_class.find(product.id)

      reloaded.assign_attributes(name: "spotify", configuration: { import_id: "i1" })
      expect(reloaded.configuration).to eq(SpotifyMetadata.new(import_id: "i1"))
      expect(reloaded.configuration_was).to eq(AppleMetadata.new(claim_token: "old"))
      expect(reloaded.changed?).to be(true)
    end
  end

  describe "blank and unknown discriminator values" do
    context "without default:" do
      it "leaves the value as a plain Hash when the discriminator is nil" do
        product = product_class.new(name: nil, configuration: { "foo" => "bar" })

        expect(product.configuration).to eq("foo" => "bar")
        expect(product.configuration).to be_a(Hash)
      end

      it "leaves the value as a plain Hash when the discriminator is blank" do
        product = product_class.new(name: "", configuration: { "foo" => "bar" })

        expect(product.configuration).to eq("foo" => "bar")
        expect(product.configuration).to be_a(Hash)
      end

      it "leaves the value as a plain Hash when the discriminator is unknown" do
        product = product_class.new(name: "unknown", configuration: { "foo" => "bar" })

        expect(product.configuration).to eq("foo" => "bar")
        expect(product.configuration).to be_a(Hash)
      end

      it "does not invoke the resolver when the discriminator is blank" do
        called = false
        klass = build_custom_product_class do
          store_model :configuration, discriminator: :name do |_name|
            called = true
            AppleMetadata
          end
        end

        klass.new(name: "").configuration
        klass.new(name: nil).configuration

        expect(called).to be(false)
      end

      it "returns nil for a nullable JSON column with nil value" do
        klass = build_custom_product_class do
          store_model :union_test, discriminator: :name do |name|
            { "apple" => AppleMetadata }[name]
          end
        end

        expect(klass.new(name: nil).union_test).to be_nil
        expect(klass.new(name: "apple").union_test).to be_nil
      end
    end

    context "with default:" do
      it "falls back to the default class when the discriminator is nil" do
        product = product_class_with_default.new(name: nil, configuration: { note: "hello" })

        expect(product.configuration).to be_a(FallbackMetadata)
        expect(product.configuration.note).to eq("hello")
      end

      it "falls back to the default class when the discriminator is blank" do
        product = product_class_with_default.new(name: "", configuration: { note: "hello" })

        expect(product.configuration).to be_a(FallbackMetadata)
        expect(product.configuration.note).to eq("hello")
      end

      it "falls back to the default class when the discriminator is unknown" do
        product = product_class_with_default.new(name: "unknown", configuration: { note: "hello" })

        expect(product.configuration).to be_a(FallbackMetadata)
        expect(product.configuration.note).to eq("hello")
      end

      it "returns nil for a nullable JSON column with nil value" do
        klass = build_custom_product_class do
          store_model :union_test, discriminator: :name, default: FallbackMetadata do |name|
            { "apple" => AppleMetadata }[name]
          end
        end

        expect(klass.new(name: nil).union_test).to be_nil
      end
    end
  end

  describe "changing the discriminator after read" do
    it "re-casts a loaded record into the new class with leftover keys in unknown_attributes" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "xyz" })
      reloaded = product_class.find(product.id)

      expect(reloaded.configuration).to be_a(AppleMetadata)

      reloaded.name = "spotify"

      expect(reloaded.configuration).to be_a(SpotifyMetadata)
      expect(reloaded.configuration.unknown_attributes).to eq("claim_token" => "xyz")

      expected_parent = StoreModel.config.enable_parent_assignment ? reloaded : nil
      expect(reloaded.configuration.parent).to eq(expected_parent)
    end

    it "preserves in-place mutations when the discriminator changes before save" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = product_class.find(product.id)

      reloaded.configuration.claim_token = "updated"
      reloaded.name = "spotify"

      expect(reloaded.configuration).to be_a(SpotifyMetadata)
      expect(reloaded.configuration.unknown_attributes).to eq("claim_token" => "updated")
      expect(reloaded.changed?).to be(true)

      reloaded.configuration.import_id = "i1"
      reloaded.save!

      saved = product_class.find(product.id)
      expect(saved.configuration).to be_a(SpotifyMetadata)
      expect(saved.configuration.import_id).to eq("i1")
      expect(saved.configuration.unknown_attributes).to eq("claim_token" => "updated")
    end

    it "re-casts an unsaved record assigned as a Hash without raising CastError" do
      product = product_class.new(name: "apple", configuration: { claim_token: "xyz" })
      expect(product.configuration).to be_a(AppleMetadata)

      product.name = "spotify"

      expect(product.configuration).to be_a(SpotifyMetadata)
      expect(product.configuration.unknown_attributes).to eq("claim_token" => "xyz")
    end

    it "re-casts an unsaved record assigned as a StoreModel instance without raising CastError" do
      product = product_class.new(name: "apple", configuration: AppleMetadata.new(claim_token: "xyz"))
      expect(product.configuration).to be_a(AppleMetadata)

      product.name = "spotify"

      expect(product.configuration).to be_a(SpotifyMetadata)
      expect(product.configuration.unknown_attributes).to eq("claim_token" => "xyz")
    end

    it "round-trips attributes through unknown_attributes when switching back" do
      product = product_class.new(name: "apple", configuration: { claim_token: "xyz" })
      expect(product.configuration).to be_a(AppleMetadata)

      product.name = "spotify"
      expect(product.configuration).to be_a(SpotifyMetadata)

      product.name = "apple"
      expect(product.configuration).to be_a(AppleMetadata)
      expect(product.configuration.claim_token).to eq("xyz")
    end

    it "reverts to a plain Hash when changed to an unknown discriminator without default:" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "xyz" })
      reloaded = product_class.find(product.id)

      expect(reloaded.configuration).to be_a(AppleMetadata)

      reloaded.name = "unknown"

      expect(reloaded.configuration).to be_a(Hash)
      expect(reloaded.configuration).to eq("claim_token" => "xyz")
    end

    it "preserves in-place mutations when reverting to a plain Hash" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = product_class.find(product.id)

      reloaded.configuration.claim_token = "mutated"
      reloaded.name = nil

      expect(reloaded.configuration).to be_a(Hash)
      expect(reloaded.configuration).to eq("claim_token" => "mutated")
    end

    it "re-casts into default: class when changed to a blank discriminator" do
      product = product_class_with_default.create!(name: "apple", configuration: { claim_token: "xyz" })
      reloaded = product_class_with_default.find(product.id)

      expect(reloaded.configuration).to be_a(AppleMetadata)

      reloaded.name = nil

      expect(reloaded.configuration).to be_a(FallbackMetadata)
      expect(reloaded.configuration.unknown_attributes).to eq("claim_token" => "xyz")
    end

    it "allows updating discriminator and attribute together via update! after a previous read" do
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[name]
        end
      end

      product = klass.create!(name: "apple", configuration: { claim_token: "old" })
      expect(product.configuration).to be_a(AppleMetadata)

      product.update!(name: "spotify", configuration: SpotifyMetadata.new(import_id: "i1"))

      reloaded = klass.find(product.id)
      expect(reloaded.configuration).to be_a(SpotifyMetadata)
      expect(reloaded.configuration.import_id).to eq("i1")
      expect(reloaded.configuration.unknown_attributes).to eq({})
    end

    it "allows updating discriminator and hash together via update! after a previous read" do
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[name]
        end
      end

      product = klass.create!(name: "apple", configuration: { claim_token: "old" })
      expect(product.configuration).to be_a(AppleMetadata)

      product.update!(name: "spotify", configuration: { import_id: "i2" })

      reloaded = klass.find(product.id)
      expect(reloaded.configuration).to be_a(SpotifyMetadata)
      expect(reloaded.configuration.import_id).to eq("i2")
      expect(reloaded.configuration.unknown_attributes).to eq({})
    end

    it "preserves in-place mutations on a FromUser attribute mutated back to the original DB value" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = product_class.find(product.id)

      reloaded.configuration = { claim_token: "new" }
      reloaded.configuration.claim_token = "old"
      reloaded.name = "spotify"

      expect(reloaded.configuration).to be_a(SpotifyMetadata)
      expect(reloaded.configuration.unknown_attributes).to eq("claim_token" => "old")
    end

    it "consistently re-casts from a StoreModel subclass to its superclass" do
      stub_const("SubAppleMetadata", Class.new(AppleMetadata) do
        attribute :extra, :string
      end)

      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata, "sub_apple" => SubAppleMetadata }[name]
        end
      end

      product = klass.create!(name: "sub_apple", configuration: { claim_token: "old", extra: "e1" })

      unmutated = klass.find(product.id)
      expect(unmutated.configuration).to be_a(SubAppleMetadata)
      unmutated.name = "apple"
      expect(unmutated.configuration.class).to eq(AppleMetadata)

      mutated = klass.find(product.id)
      mutated.configuration.claim_token = "updated"
      mutated.name = "apple"
      expect(mutated.configuration.class).to eq(AppleMetadata)
      expect(mutated.configuration.claim_token).to eq("updated")
      expect(mutated.configuration.unknown_attributes).to eq("extra" => "e1")
    end
  end

  describe "validations" do
    it "validates the resolved StoreModel class" do
      product = product_class.new(name: "apple", configuration: {})

      expect(product).to be_invalid
      expect(product.errors.messages).to eq(configuration: ["is invalid"])
      expect(product.configuration.errors.messages).to eq(claim_token: ["can't be blank"])
    end

    it "validates the default class when the discriminator is blank" do
      product = product_class_with_default.new(name: nil, configuration: {})

      expect(product).to be_invalid
      expect(product.errors.messages).to eq(configuration: ["is invalid"])
      expect(product.configuration.errors.messages).to eq(note: ["can't be blank"])
    end

    it "does not fail or raise when the value remains a plain Hash" do
      product = product_class.new(name: nil, configuration: { "raw" => true })

      expect(product).to be_valid
    end

    it "handles nil values according to allow_nil" do
      expect(product_class.new(name: "apple", configuration: nil)).to be_invalid

      allow_nil_class = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata }[name]
        end

        validates :configuration, store_model: true, allow_nil: true
      end

      expect(allow_nil_class.new(name: "apple", configuration: nil)).to be_valid
    end

    it "supports merge_errors: true" do
      merged_class = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata }[name]
        end

        validates :configuration, store_model: { merge_errors: true }
      end

      product = merged_class.new(name: "apple", configuration: {})
      expect(product).to be_invalid
      expect(product.errors.messages).to eq(configuration: ["Claim token can't be blank"])
    end
  end

  describe "ActiveRecord integration details" do
    it "keeps type_for_attribute returning the declared JSON type" do
      expect(product_class.type_for_attribute(:configuration)).to be_a(ActiveRecord::Type::Json)
      expect(product_class.type_for_attribute(:configuration).type).to eq(:json)
    end

    it "raises MissingAttributeError when the column was not selected" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "abc" })
      partial = product_class.select(:id, :name).find(product.id)

      expect { partial.configuration }.to raise_error(ActiveModel::MissingAttributeError)
    end

    it "supports dup without sharing state across copies" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "abc" })
      reloaded = product_class.find(product.id)
      expect(reloaded.configuration).to be_a(AppleMetadata)

      copy = reloaded.dup
      copy.name = "spotify"

      expect(copy.configuration).to be_a(SpotifyMetadata)
      expect(reloaded.configuration).to be_a(AppleMetadata)
    end

    it "allows overriding the reader in the same class and calling super" do
      override_called = false
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata }[name]
        end

        define_method(:configuration) do
          override_called = true
          super()
        end
      end

      product = klass.new(name: "apple", configuration: { claim_token: "abc" })
      expect(product.configuration).to be_a(AppleMetadata)
      expect(product.configuration.claim_token).to eq("abc")
      expect(override_called).to be(true)
    end

    it "works in subclasses" do
      subclass = Class.new(product_class)
      product = subclass.new(name: "spotify", configuration: { import_id: "i1" })

      expect(product.configuration).to be_a(SpotifyMetadata)
      expect(product.configuration.import_id).to eq("i1")
    end

    it "allows a subclass to override store_model for the same attribute without affecting the parent" do
      subclass = Class.new(product_class) do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => SpotifyMetadata }[name]
        end
      end

      child = subclass.new(name: "apple", configuration: { import_id: "child_id" })
      parent = product_class.new(name: "apple", configuration: { claim_token: "parent_token" })

      expect(child.configuration).to be_a(SpotifyMetadata)
      expect(child.configuration.import_id).to eq("child_id")
      expect(parent.configuration).to be_a(AppleMetadata)
      expect(parent.configuration.claim_token).to eq("parent_token")
    end

    it "resolves unsynced attributes on frozen and destroyed records without raising FrozenError" do
      captured_token = nil
      captured_parent = nil

      destroy_class = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata }[name]
        end

        after_destroy do
          captured_token = configuration.claim_token
          captured_parent = configuration.parent
        end
      end

      product = destroy_class.create!(name: "apple", configuration: { claim_token: "secret" })

      frozen_record = destroy_class.find(product.id).freeze
      expect(frozen_record.configuration).to be_a(AppleMetadata)
      expect(frozen_record.configuration.claim_token).to eq("secret")

      partial_frozen = destroy_class.select(:id, :name).find(product.id).freeze
      expect { partial_frozen.configuration }.to raise_error(ActiveModel::MissingAttributeError)

      destroyed = destroy_class.find(product.id).destroy!
      expect(captured_token).to eq("secret")
      expect(captured_parent).to eq(StoreModel.config.enable_parent_assignment ? destroyed : nil)
      expect(destroy_class.exists?(product.id)).to be(false)
    end

    it "syncs on read_attribute / [] and resets on write_attribute / []=" do
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[name]
        end
      end

      product = klass.create!(name: "apple", configuration: { claim_token: "abc" })
      reloaded = klass.find(product.id)

      expect(reloaded[:configuration]).to be_a(AppleMetadata)
      expect(reloaded.read_attribute(:configuration)).to be_a(AppleMetadata)

      reloaded.name = "spotify"
      expect(reloaded[:configuration]).to be_a(SpotifyMetadata)

      reloaded.write_attribute(:configuration, SpotifyMetadata.new(import_id: "i1"))
      reloaded.save!

      expect(klass.find(product.id).configuration).to eq(SpotifyMetadata.new(import_id: "i1"))
    end
  end

  describe "error handling" do
    it "raises ArgumentError when no block is given" do
      expect do
        build_custom_product_class do
          store_model :configuration, discriminator: :name
        end
      end.to raise_error(ArgumentError, "block is required")
    end

    it "raises ExpandWrapperError when default: is not a StoreModel::Model class" do
      expect do
        build_custom_product_class do
          store_model :configuration, discriminator: :name, default: String do |_name|
            AppleMetadata
          end
        end
      end.to raise_error(StoreModel::Types::ExpandWrapperError, "String is an invalid model klass")
    end

    it "raises ExpandWrapperError when default: is false" do
      expect do
        build_custom_product_class do
          store_model :configuration, discriminator: :name, default: false do |_name|
            AppleMetadata
          end
        end
      end.to raise_error(StoreModel::Types::ExpandWrapperError, "false is an invalid model klass")
    end

    it "raises ExpandWrapperError when the resolver returns a non-StoreModel object" do
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name do |_name|
          "NotAModel"
        end
      end

      expect { klass.new(name: "apple").configuration }.to raise_error(
        StoreModel::Types::ExpandWrapperError,
        '"NotAModel" is an invalid model klass'
      )
    end

    it "raises ExpandWrapperError when the resolver returns false even if default: is set" do
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name, default: FallbackMetadata do |_name|
          false
        end
      end

      expect { klass.new(name: "apple").configuration }.to raise_error(
        StoreModel::Types::ExpandWrapperError,
        "false is an invalid model klass"
      )
    end
  end
end
