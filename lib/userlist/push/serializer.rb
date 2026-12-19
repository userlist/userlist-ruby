require 'set'
require 'date'
require 'time'

module Userlist
  class Push
    class Serializer
      def self.serialize(resource, **options)
        new(**options).serialize(resource)
      end

      attr_reader :context

      def initialize(context:)
        @context = context
      end

      def serialize(resource)
        resource = serialize_resource(resource) if resource.is_a?(Userlist::Push::Resource)
        resource
      end

      def serialize?(resource)
        method_name = "#{context}?"

        resource.respond_to?(method_name) &&
          resource.public_send(method_name)
      end

    private

      def serialize_resource(resource)
        return resource.identifier if serialized_resources.include?(resource)

        serialized_resources << resource

        return unless serialize?(resource)

        serialized = {}

        resource.attribute_names.each do |name|
          serialized[name] = serialize_value(resource.send(name))
        end

        resource.association_names.each do |name|
          next unless result = serialize_association(resource.send(name))

          serialized[name] = result
        end

        serialized
      end

      def serialize_value(value)
        case value
        when Hash
          value.transform_values { |item| serialize_value(item) }
        when Array
          value.map { |item| serialize_value(item) }
        else
          date_or_time?(value) ? value.iso8601 : value
        end
      end

      # Uses is_a? rather than case/when so ActiveSupport::TimeWithZone,
      # which only claims to be a Time via is_a?, is converted as well.
      def date_or_time?(value)
        value.is_a?(Time) || value.is_a?(Date)
      end

      def serialize_association(association)
        return unless association

        case association
        when Userlist::Push::ResourceCollection
          serialize_collection(association)
        when Userlist::Push::Resource
          serialize_resource(association)
        else
          raise "Cannot serialize association type: #{association.class}"
        end
      end

      def serialize_collection(collection)
        serialized = collection
          .map(&method(:serialize_association))
          .compact
          .reject(&:empty?)

        serialized unless serialized.empty?
      end

      def serialized_resources
        @serialized_resources ||= Set.new
      end
    end
  end
end
