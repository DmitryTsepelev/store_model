# frozen_string_literal: true

module StoreModel
  module DiscriminatedStoreModel
    # Resolves the original (database) StoreModel class for a discriminated attribute
    # so dirty tracking (`*_was`, `changes`, `changed?`) compares against the original type.
    module OriginalClassResolver
      module_function

      def resolve(record, attributes, current_klass, spec, &resolve_value)
        return current_klass if record.new_record?

        canonical = DiscriminatedStoreModel.canonical_attribute_name(record.class, spec.discriminator)
        if record.has_attribute?(canonical)
          attr = attributes[canonical]
          return attr.changed? ? resolve_value.call(attr.original_value) : current_klass
        end

        resolve_from_snapshot(record, attributes, current_klass, spec, &resolve_value)
      end

      def resolve_from_snapshot(record, attributes, current_klass, spec)
        return current_klass unless any_non_discriminated_change?(record, attributes)

        yield original_record_snapshot(record, attributes).public_send(spec.discriminator)
      end

      def any_non_discriminated_change?(record, attributes)
        discriminated = record.class._discriminated_store_models
        attributes.each_value.any? do |attr|
          !discriminated.key?(attr.name) && attr.initialized? && attr.changed?
        end
      end

      def original_record_snapshot(record, attributes)
        discriminated = record.class._discriminated_store_models
        original_attrs = attributes.map { |attr| original_attribute_for_snapshot(attr, discriminated) }
        snapshot = record.clone
        snapshot.instance_variable_set(:@attributes, original_attrs)
        snapshot
      end

      def original_attribute_for_snapshot(attr, discriminated)
        return attr unless attr.initialized?

        orig = DiscriminatedStoreModel.original_attribute_of(attr)
        return orig if orig
        return attr if discriminated.key?(attr.name) || !attr.changed_in_place?

        ActiveModel::Attribute.from_database(attr.name, attr.original_value_for_database, attr.type)
      end
    end
  end
end
