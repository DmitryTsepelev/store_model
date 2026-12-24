# frozen_string_literal: true

require "active_model/attribute_mutation_tracker"

module StoreModel
  module DiscriminatedStoreModel
    # Syncs discriminated attributes before dirty checks so comparisons always
    # run against consistent StoreModel types for both current and original values.
    class MutationTracker < ActiveModel::AttributeMutationTracker
      def initialize(attributes, record)
        super(attributes)
        @record = record
      end

      def changed?(attr_name, **)
        sync_if_dirty(attr_name)
        super
      end

      def original_value(attr_name)
        return super unless active_discriminated_attribute?(attr_name)

        Synchronizer.original_value(@record, @attributes, attr_name) { super }
      end

      def changed_in_place?(attr_name)
        sync_if_dirty(attr_name)
        super
      end

      private

      def active_discriminated_attribute?(attr_name)
        !@attributes.frozen? &&
          @record.send(:_current_attributes?, @attributes) &&
          @record.class._discriminated_store_models.key?(attr_name)
      end

      def sync_if_dirty(attr_name)
        return unless active_discriminated_attribute?(attr_name)

        current = @attributes[attr_name]
        return unless current.initialized? && (current.came_from_user? || current.changed_in_place?)

        spec = @record.class._discriminated_store_models[attr_name]
        Synchronizer.sync(@record, @attributes, attr_name, spec, preserve_baseline: true)
      end
    end
  end
end
