# frozen_string_literal: true

module PackageMetrics
  module Graph
    # Resolves constant references to internal types using lexical nesting.
    # Single-segment names are looked up from the innermost scope outward; paths
    # resolve their first segment lexically and then the longest defined suffix
    # from the resolved namespace. Absolute names start at the root. Results are
    # memoized per analysis.
    class NamespaceResolver
      def initialize(registry)
        @registry = registry
        @cache = {}
      end

      def resolve(reference)
        key = [reference.raw_name, reference.absolute?, reference.lexical_nesting]
        return @cache[key] if @cache.key?(key)

        @cache[key] = compute(reference)
      end

      private

      def compute(reference)
        return resolve_from_root(reference.raw_name) if reference.absolute?

        segments = reference.raw_name.split("::")
        return resolve_simple(reference, segments.first) if segments.length == 1

        resolve_path(reference, segments)
      end

      def resolve_simple(reference, name)
        reference.lexical_nesting.each do |namespace|
          type = accepted(@registry.resolve_exact("#{namespace}::#{name}"))
          return type if type
        end
        accepted(@registry.resolve_exact(name))
      end

      def resolve_path(reference, segments)
        first = segments.first
        rest = segments.drop(1).join("::")

        reference.lexical_nesting.each do |namespace|
          first_type = @registry.resolve_exact("#{namespace}::#{first}")
          next unless first_type

          type = resolve_from_root("#{first_type.qualified_name}::#{rest}")
          return type if type
        end

        first_type = @registry.resolve_exact(first)
        return resolve_from_root("#{first_type.qualified_name}::#{rest}") if first_type

        resolve_from_root(reference.raw_name)
      end

      def resolve_from_root(qualified_name)
        accepted(@registry.resolve(qualified_name))
      end

      def accepted(type)
        type unless type&.namespace_only?
      end
    end
  end
end
