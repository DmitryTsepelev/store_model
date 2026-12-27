# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Records with broken nested values in the database" do
  let(:model_class) do
    Class.new do
      include StoreModel::Model

      attribute :title, :string
      attribute :bicycles, Bicycle.to_array_type
      attribute :suppliers, Supplier.to_hash_type
    end
  end

  let(:outer_class) do
    nested_class = model_class
    polymorphic_type = one_of.to_type

    Class.new do
      include StoreModel::Model

      attribute :list, nested_class.to_array_type
      attribute :map, nested_class.to_hash_type
      attribute :polymorphic, polymorphic_type
    end
  end

  let(:one_of) do
    klass = model_class
    StoreModel.one_of { klass }
  end

  let(:broken) { { "title" => "a", "bicycles" => "garbage", "suppliers" => "garbage" } }

  let(:product_class) do
    column_type = type
    build_custom_product_class { attribute :configuration, column_type }
  end

  let(:product) do
    id = product_class.create!.id
    product_class.where(id: id).update_all(["configuration = ?", stored_value.to_json])
    product_class.find(id)
  end

  shared_examples "a record that can be read and saved" do
    it "reads the broken values as empty ones" do
      expect(models).to all(have_attributes(title: "a", bicycles: [], suppliers: {}))
    end

    it "saves a change of another column and keeps the stored value" do
      models
      product.update!(name: "renamed")

      reloaded = product_class.find(product.id)
      expect(reloaded.name).to eq("renamed")
      expect(reloaded.configuration_before_type_cast).to eq(stored_value.to_json)
    end
  end

  context "when the column holds one model" do
    let(:type) { model_class.to_type }
    let(:stored_value) { broken }
    let(:models) { [product.configuration] }

    include_examples "a record that can be read and saved"

    context "when the model is polymorphic" do
      let(:type) { one_of.to_type }

      include_examples "a record that can be read and saved"
    end
  end

  context "when the column holds an array" do
    let(:type) { model_class.to_array_type }
    let(:stored_value) { [broken] }
    let(:models) { product.configuration }

    include_examples "a record that can be read and saved"

    context "when the models are polymorphic" do
      let(:type) { one_of.to_array_type }

      include_examples "a record that can be read and saved"
    end
  end

  context "when the column holds a hash" do
    let(:type) { model_class.to_hash_type }
    let(:stored_value) { { "first" => broken } }
    let(:models) { product.configuration.values }

    include_examples "a record that can be read and saved"

    context "when the models are polymorphic" do
      let(:type) { one_of.to_hash_type }

      include_examples "a record that can be read and saved"
    end
  end

  context "when an empty array is stored in place of a model" do
    let(:type) { outer_class.to_type }
    let(:stored_value) { { "list" => [[]], "map" => { "first" => [] } } }

    it "reads it as an empty model" do
      models = product.configuration.list + product.configuration.map.values
      expect(models).to eq([model_class.new, model_class.new])
    end
  end

  context "when the broken value is two levels deep" do
    let(:type) { outer_class.to_type }
    let(:stored_value) { { "list" => [broken], "map" => { "first" => broken }, "polymorphic" => broken } }
    let(:models) do
      configuration = product.configuration
      [*configuration.list, *configuration.map.values, configuration.polymorphic]
    end

    include_examples "a record that can be read and saved"
  end

  context "when an integer attribute holds true or an array" do
    let(:counter_class) do
      Class.new do
        include StoreModel::Model

        attribute :count, :integer
      end
    end

    context "when the column holds one model" do
      let(:type) { counter_class.to_type }
      let(:stored_value) { { "count" => true } }

      it "reads true as 1" do
        expect(product.configuration.count).to eq(1)
      end
    end

    context "when the column holds an array" do
      let(:type) { counter_class.to_array_type }
      let(:stored_value) { [{ "count" => true }, { "count" => [1] }] }

      it "reads true as 1 and the array as nil" do
        expect(product.configuration.map(&:count)).to eq([1, nil])
      end
    end

    context "when the column holds a hash" do
      let(:type) { counter_class.to_hash_type }
      let(:stored_value) { { "first" => { "count" => true }, "second" => { "count" => [1] } } }

      it "reads true as 1 and the array as nil" do
        expect(product.configuration.transform_values(&:count)).to eq("first" => 1, "second" => nil)
      end
    end
  end
end
