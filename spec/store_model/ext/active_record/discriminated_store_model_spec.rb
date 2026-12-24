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

    it "preserves an assigned StoreModel subclass instance and its identity" do
      stub_const("SubAppleMetadata", Class.new(AppleMetadata) do
        attribute :extra, :string
      end)

      sub = SubAppleMetadata.new(claim_token: "a", extra: "e")
      product = product_class.new(name: "apple", configuration: sub)

      expect(product.configuration).to be(sub)
      expect(product.configuration).to be_a(SubAppleMetadata)
      expect(product.configuration.extra).to eq("e")
      expect(product.configuration.unknown_attributes).to eq({})
    end

    it "memoizes discriminator resolution across repeated reads and writes with the same discriminator" do
      calls = 0
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          calls += 1
          { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[name]
        end
      end

      product = klass.create!(name: "apple", configuration: { claim_token: "abc" })
      reloaded = klass.find(product.id)
      calls = 0

      reloaded.configuration
      reloaded.configuration
      expect(calls).to eq(1)

      reloaded.configuration = { claim_token: "def" }
      reloaded.configuration
      expect(calls).to eq(1)

      unknown = klass.find(product.id)
      unknown.name = "unknown"
      calls = 0
      unknown.configuration
      unknown.configuration
      expect(calls).to eq(1)

      unknown.name = "spotify"
      unknown.configuration
      unknown.configuration
      expect(calls).to eq(2)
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

    it "casts hash values when discriminator is set in before_create or a later before_save" do
      before_create_class = build_custom_product_class do
        store_model :configuration, discriminator: :name, default: FallbackMetadata do |name|
          { "apple" => TypedMetadata }[name]
        end

        before_create { self.name ||= "apple" }
      end

      product = before_create_class.create!(configuration: { count: "42" })
      raw = ActiveRecord::Base.connection.select_value(
        "SELECT configuration FROM products WHERE id = #{product.id}"
      )
      expect(ActiveSupport::JSON.decode(raw)).to include("count" => 42, "role" => "member")

      later_before_save_class = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => TypedMetadata }[name]
        end

        before_save { self.name ||= "apple" }
      end

      product2 = later_before_save_class.create!(configuration: { count: "7" })
      raw2 = ActiveRecord::Base.connection.select_value(
        "SELECT configuration FROM products WHERE id = #{product2.id}"
      )
      expect(ActiveSupport::JSON.decode(raw2)).to include("count" => 7, "role" => "member")
    end

    it "syncs with a discriminator changed in before_update" do
      before_update_class = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => TypedMetadata, "spotify" => SpotifyMetadata }[name]
        end

        before_update { self.name = "spotify" }
      end

      product = before_update_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = before_update_class.find(product.id)
      reloaded.update!(configuration: '{"import_id":"from_callback"}')

      saved = before_update_class.find(product.id)
      expect(saved.configuration).to be_a(SpotifyMetadata)
      expect(saved.configuration.import_id).to eq("from_callback")
    end

    it "preserves per-instance serialization options in update_columns, insert_all, upsert_all, and where" do
      StoreModel.config.serialize_unknown_attributes = false

      model = TypedMetadata.new(claim_token: "a", status: :archived)
      model.serialize_unknown_attributes = true
      model.serialize_enums_using_as_json = false
      model.unknown_attributes["keep_me"] = "yes"

      product = unvalidated_class.create!(name: "apple", configuration: {})
      product.update_columns(configuration: model)

      raw = ActiveRecord::Base.connection.select_value(
        "SELECT configuration FROM products WHERE id = #{product.id}"
      )
      expect(ActiveSupport::JSON.decode(raw)).to include("keep_me" => "yes", "status" => 1)
      expect(unvalidated_class.where(configuration: model).pluck(:id)).to eq([product.id])

      unvalidated_class.insert_all!([{ name: "apple", configuration: model }])
      inserted = unvalidated_class.order(:id).last
      inserted_raw = ActiveRecord::Base.connection.select_value(
        "SELECT configuration FROM products WHERE id = #{inserted.id}"
      )
      expect(ActiveSupport::JSON.decode(inserted_raw)).to include("keep_me" => "yes", "status" => 1)

      unvalidated_class.upsert_all([{ id: inserted.id, name: "apple", configuration: model }])
      upserted_raw = ActiveRecord::Base.connection.select_value(
        "SELECT configuration FROM products WHERE id = #{inserted.id}"
      )
      expect(ActiveSupport::JSON.decode(upserted_raw)).to include("keep_me" => "yes", "status" => 1)
    end

    it "allows update_columns after a prior read when switching discriminator and StoreModel class" do
      product = unvalidated_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = unvalidated_class.find(product.id)
      expect(reloaded.configuration).to be_a(TypedMetadata)

      reloaded.update_columns(name: "spotify", configuration: SpotifyMetadata.new(import_id: "i1"))

      expect(reloaded.configuration).to be_a(SpotifyMetadata)
      expect(reloaded.configuration.import_id).to eq("i1")
      saved = unvalidated_class.find(product.id)
      expect(saved.configuration).to be_a(SpotifyMetadata)
      expect(saved.configuration.import_id).to eq("i1")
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
      expect(reloaded.changed?).to be(false)
      expect(reloaded.configuration_changed?).to be(false)
      expect(reloaded.changes).to eq({})
      expect(reloaded.will_save_change_to_configuration?).to be(false)
      expect(reloaded.configuration_was).to eq(AppleMetadata.new(claim_token: "old"))
    end

    it "does not mark a loaded record dirty when assigning an equal value without a prior read" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = product_class.find(product.id)

      reloaded.configuration = AppleMetadata.new(claim_token: "old")
      expect(reloaded.changed?).to be(false)
      expect(reloaded.configuration_changed?).to be(false)
      expect(reloaded.changes).to eq({})

      reloaded2 = product_class.find(product.id)
      reloaded2.configuration = { claim_token: "old" }
      expect(reloaded2.changed?).to be(false)
    end

    it "reports the original StoreModel class in *_was when discriminator and value both change" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = product_class.find(product.id)

      reloaded.assign_attributes(name: "spotify", configuration: { import_id: "i1" })
      expect(reloaded.changed?).to be(true)
      expect(reloaded.configuration_was).to eq(AppleMetadata.new(claim_token: "old"))
      expect(reloaded.changes["configuration"]).to eq(
        [AppleMetadata.new(claim_token: "old"), SpotifyMetadata.new(import_id: "i1")]
      )
      expect(reloaded.configuration).to eq(SpotifyMetadata.new(import_id: "i1"))
    end

    it "keeps the original class in *_was even if read after changing discriminator and then reassigned" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = product_class.find(product.id)

      reloaded.name = "spotify"
      expect(reloaded.configuration).to be_a(SpotifyMetadata)
      expect(reloaded.configuration_changed?).to be(false)
      expect(reloaded.configuration_was).to eq(AppleMetadata.new(claim_token: "old"))

      reloaded.configuration = { import_id: "i1" }
      expect(reloaded.configuration_was).to eq(AppleMetadata.new(claim_token: "old"))
      expect(reloaded.changes["configuration"]).to eq(
        [AppleMetadata.new(claim_token: "old"), SpotifyMetadata.new(import_id: "i1")]
      )

      reloaded.save!
      expect(reloaded.configuration_before_last_save).to eq(AppleMetadata.new(claim_token: "old"))
      reloaded.name = "apple"
      expect(reloaded.configuration_before_last_save).to eq(AppleMetadata.new(claim_token: "old"))
    end

    it "keeps the original class in *_was and saved_changes when mutated in place after changing discriminator" do
      captured_saved_changes = nil
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[name]
        end

        after_save { captured_saved_changes = saved_changes["configuration"] }
      end

      product = klass.create!(name: "apple", configuration: { claim_token: "old" })
      reloaded = klass.find(product.id)

      reloaded.name = "spotify"
      reloaded.configuration.import_id = "i1"

      expect(reloaded.configuration_changed?).to be(true)
      expect(reloaded.configuration_was).to eq(AppleMetadata.new(claim_token: "old"))
      expect(reloaded.changes["configuration"].map(&:class)).to eq([AppleMetadata, SpotifyMetadata])

      reloaded.save!

      expect(reloaded.saved_changes["configuration"].map(&:class)).to eq([AppleMetadata, SpotifyMetadata])
      expect(reloaded.configuration_before_last_save).to eq(AppleMetadata.new(claim_token: "old"))
      expect(captured_saved_changes.map(&:class)).to eq([AppleMetadata, SpotifyMetadata])
    end

    it "keeps the original class in *_was for aliased column and method discriminators including in-place mutations" do
      alias_class = build_custom_product_class do
        alias_attribute :platform, :name
        store_model :configuration, discriminator: :platform do |platform|
          { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[platform]
        end
      end

      product = alias_class.create!(platform: "apple", configuration: { claim_token: "old" })
      reloaded = alias_class.find(product.id)
      reloaded.assign_attributes(platform: "spotify", configuration: { import_id: "i1" })
      expect(reloaded.configuration_was).to eq(AppleMetadata.new(claim_token: "old"))

      method_class = build_custom_product_class do
        store_model :configuration, discriminator: :normalized_name do |name|
          { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[name]
        end

        define_method(:normalized_name) { name&.downcase }
      end

      product2 = method_class.create!(name: "APPLE", configuration: { claim_token: "old" })
      reloaded2 = method_class.find(product2.id)
      reloaded2.assign_attributes(name: "SPOTIFY", configuration: { import_id: "i1" })
      expect(reloaded2.configuration_was).to eq(AppleMetadata.new(claim_token: "old"))

      reloaded3 = method_class.find(product2.id)
      reloaded3.name.replace("SPOTIFY")
      reloaded3.configuration.import_id = "i1"
      expect(reloaded3.configuration_was).to eq(AppleMetadata.new(claim_token: "old"))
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

    it "marks the attribute invalid when the discriminator does not resolve and no default: is set" do
      blank_product = product_class.new(name: nil, configuration: { "raw" => true })
      expect(blank_product).to be_invalid
      expect(blank_product.errors.messages).to eq(configuration: ["is invalid"])

      unknown_product = product_class.new(name: "aple", configuration: { "anything" => 1 })
      expect(unknown_product).to be_invalid
      expect(unknown_product.errors.messages).to eq(configuration: ["is invalid"])
    end

    it "adds a validation error instead of raising ExpandWrapperError when resolver returns a non-model" do
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name do |_name|
          "NotAModel"
        end

        validates :configuration, store_model: true
      end

      product = klass.new(name: "apple", configuration: { claim_token: "abc" })
      expect(product).to be_invalid
      expect(product.errors.messages).to eq(configuration: ["is invalid"])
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
      expect(product_class.type_for_attribute(:configuration)).to be_a(StoreModel::Types::DiscriminatedJson)
      expect(product_class.type_for_attribute(:configuration).type).to eq(:json)
    end

    it "does not expose internal _discriminated_store_models helpers on record instances" do
      product = product_class.new
      expect(product).not_to respond_to(:_discriminated_store_models)
      expect(product).not_to respond_to(:_discriminated_store_models?)
    end

    it "does not raise on inspect, attribute_for_inspect, serialization, or valid? when discriminator is unselected" do
      isolated_class = Class.new(ActiveRecord::Base) do
        self.table_name = "products"

        def self.model_name
          ActiveModel::Name.new(self, nil, "product")
        end

        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[name]
        end

        validates :configuration, store_model: true
      end

      product = isolated_class.create!(name: "apple", configuration: { claim_token: "abc" })
      partial = isolated_class.select(:id, :configuration).find(product.id)

      expect { partial.inspect }.not_to raise_error
      expect(partial.inspect).to include("claim_token")
      expect(partial.attribute_for_inspect(:configuration)).to include("claim_token")
      expect(partial.as_json["configuration"]).to eq("claim_token" => "abc")
      expect(partial.changed?).to be(false)
      expect(partial.valid?).to be(false)
      expect(partial.errors.messages).to eq(configuration: ["is invalid"])
      expect { partial.configuration }.to raise_error(ActiveModel::MissingAttributeError)
    end

    it "does not raise on inspect or serialization when resolver returns a non-StoreModel object" do
      klass = build_custom_product_class do
        store_model :configuration, discriminator: :name do |_name|
          "NotAModel"
        end
      end

      product = klass.new(name: "apple", configuration: { "claim_token" => "abc" })
      expect { product.inspect }.not_to raise_error
      expect(product.inspect).to include("claim_token")
      expect(product.as_json["configuration"]).to eq("claim_token" => "abc")
    end

    it "preserves ActiveRecord::Encryption encrypts wrappers across reads, mutations, and discriminator switches" do
      ActiveRecord::Encryption.configure(
        primary_key: "test_primary_key_1234567890123456",
        deterministic_key: "test_deterministic_key_1234567890",
        key_derivation_salt: "test_salt_1234567890123456789012"
      )

      encrypted_class = build_custom_product_class do
        store_model :union_test, discriminator: :name do |name|
          { "apple" => AppleMetadata, "spotify" => SpotifyMetadata }[name]
        end

        encrypts :union_test
      end

      product = encrypted_class.create!(name: "apple", union_test: { claim_token: "secret" })
      raw_before = ActiveRecord::Base.connection.select_value(
        "SELECT union_test FROM products WHERE id = #{product.id}"
      )
      expect(raw_before).not_to include("secret")
      expect(ActiveSupport::JSON.decode(raw_before)).to have_key("p")

      reloaded = encrypted_class.find(product.id)
      expect(reloaded.union_test).to be_a(AppleMetadata)
      expect(reloaded.union_test.claim_token).to eq("secret")
      expect(reloaded.union_test.unknown_attributes).to eq({})

      reloaded.union_test.claim_token = "updated_secret"
      reloaded.save!

      raw_after = ActiveRecord::Base.connection.select_value(
        "SELECT union_test FROM products WHERE id = #{product.id}"
      )
      expect(raw_after).not_to include("updated_secret")
      expect(ActiveSupport::JSON.decode(raw_after)).to have_key("p")
      expect(encrypted_class.find(product.id).union_test.claim_token).to eq("updated_secret")

      switched = encrypted_class.find(product.id)
      switched.name = "spotify"
      expect(switched.union_test).to be_a(SpotifyMetadata)
      expect(switched.union_test.unknown_attributes).to eq("claim_token" => "updated_secret")

      direct = encrypted_class.find(product.id)
      expect(direct.union_test).to be_a(AppleMetadata)
      direct.update_columns(name: "spotify", union_test: SpotifyMetadata.new(import_id: "enc_i1"))
      raw_direct = ActiveRecord::Base.connection.select_value(
        "SELECT union_test FROM products WHERE id = #{product.id}"
      )
      expect(raw_direct).not_to include("enc_i1")
      expect(ActiveSupport::JSON.decode(raw_direct)).to have_key("p")
      expect(encrypted_class.find(product.id).union_test).to eq(SpotifyMetadata.new(import_id: "enc_i1"))

      subclass = Class.new(encrypted_class) do
        store_model :union_test, discriminator: :name do |name|
          { "apple" => SpotifyMetadata }[name]
        end
      end
      expect(subclass.type_for_attribute(:union_test)).to be_a(ActiveRecord::Encryption::EncryptedAttributeType)
    end

    if ActiveRecord::Base.respond_to?(:normalizes)
      it "preserves ActiveRecord normalizes wrappers" do
        normalized_class = build_custom_product_class do
          store_model :configuration, discriminator: :name do |name|
            { "apple" => AppleMetadata }[name]
          end

          normalizes :configuration, with: lambda { |model|
            model.claim_token = model.claim_token&.strip if model.is_a?(AppleMetadata)
            model
          }
        end

        product = normalized_class.create!(name: "apple", configuration: { claim_token: "  trimmed  " })
        expect(product.configuration.claim_token).to eq("trimmed")
        expect(normalized_class.find(product.id).configuration.claim_token).to eq("trimmed")
      end
    end

    it "raises a clear error when wrapped in an unsupported decorator such as store_attribute TypedStore" do
      wrapped_class = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          { "apple" => AppleMetadata }[name]
        end

        store_attribute :configuration, :extra_key, :string
      end

      product = wrapped_class.new(name: "apple", configuration: { claim_token: "abc" })
      expect { product.configuration }.to raise_error(
        ArgumentError,
        /unsupported type ActiveRecord::Type::TypedStore/
      )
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

    it "resolves and caches unsynced attributes on frozen and destroyed records without raising FrozenError" do
      captured_token = nil
      captured_mutated = nil
      captured_same_object = nil
      captured_parent = nil
      resolver_calls = 0

      destroy_class = build_custom_product_class do
        store_model :configuration, discriminator: :name do |name|
          resolver_calls += 1
          { "apple" => AppleMetadata }[name]
        end

        after_destroy do
          first = configuration
          captured_token = first.claim_token
          captured_parent = first.parent
          first.claim_token = "mutated_in_after_destroy"
          captured_mutated = configuration.claim_token
          captured_same_object = configuration.equal?(first)
        end
      end

      product = destroy_class.create!(name: "apple", configuration: { claim_token: "secret" })

      frozen_record = destroy_class.find(product.id).freeze
      resolver_calls = 0
      first_read = frozen_record.configuration
      second_read = frozen_record.configuration
      expect(first_read).to be_a(AppleMetadata)
      expect(first_read.claim_token).to eq("secret")
      expect(second_read).to be(first_read)
      expect(resolver_calls).to eq(1)

      partial_frozen = destroy_class.select(:id, :name).find(product.id).freeze
      expect { partial_frozen.configuration }.to raise_error(ActiveModel::MissingAttributeError)

      destroyed = destroy_class.find(product.id).destroy!
      expect(captured_token).to eq("secret")
      expect(captured_mutated).to eq("mutated_in_after_destroy")
      expect(captured_same_object).to be(true)
      expect(captured_parent).to eq(StoreModel.config.enable_parent_assignment ? destroyed : nil)
      expect(destroy_class.exists?(product.id)).to be(false)
    end

    it "matches StoreModel::Base parent assignment on frozen records even when config changes after boot" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "secret" })
      frozen_record = product_class.find(product.id).freeze

      StoreModel.config.enable_parent_assignment = !StoreModel.config.enable_parent_assignment
      expected_parent = frozen_record.is_a?(StoreModel::Base) ? frozen_record : nil

      expect(frozen_record.configuration.parent).to eq(expected_parent)
    end

    it "invalidates frozen cache across reload and dup and works without StoreModel::Base loaded" do
      product = product_class.create!(name: "apple", configuration: { claim_token: "v1" })
      record = product_class.find(product.id).freeze
      expect(record.configuration.claim_token).to eq("v1")

      product_class.where(id: product.id).update_all(configuration: { claim_token: "v2" })
      record.reload.freeze
      expect(record.configuration.claim_token).to eq("v2")

      copy = record.dup.freeze
      expect(copy.configuration).not_to be(record.configuration)
      expect(copy.configuration.claim_token).to eq("v2")

      hide_const("StoreModel::Base") if defined?(StoreModel::Base)
      standalone_frozen = product_class.find(product.id).freeze
      expect(standalone_frozen.configuration).to be_a(AppleMetadata)
      expect(standalone_frozen.configuration.claim_token).to eq("v2")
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
