# frozen_string_literal: true

require "package_metrics/parser/type_definition"

module PackageMetrics
  module Graph
    # FQN to TypeDefinition index. Reopenings of the same type are merged and
    # anonymous types are kept individually by their synthetic id.
    class TypeRegistry
      def initialize
        @types = {}
      end

      def add(type)
        key = identity(type)
        @types[key] = @types.key?(key) ? @types[key].merge(type) : type
        self
      end

      def register_all(types)
        types.each { |type| add(type) }
        self
      end

      # Resolves an exact qualified name or, failing that, the longest defined
      # prefix (so `A::B::C` can resolve to the defined type `A::B`).
      def resolve(qualified_name)
        return nil if qualified_name.nil? || qualified_name.empty?
        return @types[named_key(qualified_name)] if @types.key?(named_key(qualified_name))

        parts = qualified_name.split("::")
        (parts.length - 1).downto(1) do |length|
          prefix = parts.first(length).join("::")
          return @types[named_key(prefix)] if @types.key?(named_key(prefix))
        end

        nil
      end

      def resolve_exact(qualified_name)
        return nil if qualified_name.nil? || qualified_name.empty?

        @types[named_key(qualified_name)]
      end

      def types_in_namespace(namespace)
        sorted_types.select { |type| type.namespace == namespace }
      end

      def counted_types
        sorted_types.reject(&:namespace_only?)
      end

      def all_types
        sorted_types
      end

      def each(&)
        @types.each_value(&)
      end

      def size
        @types.size
      end

      private

      def identity(type)
        type.anonymous? ? [:anonymous, type.synthetic_id] : named_key(type.qualified_name)
      end

      def named_key(qualified_name)
        [:named, qualified_name]
      end

      def sorted_types
        @types.values.sort_by { |type| type.qualified_name || type.synthetic_id }
      end
    end
  end
end
