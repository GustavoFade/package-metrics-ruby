# frozen_string_literal: true

module PackageMetrics
  module Graph
    # A directed edge between two distinct packages. Edges are unique by pair,
    # so multiple origins between the same packages collapse into one.
    class Dependency
      ORIGINS = %i[constant load].freeze

      attr_reader :source, :target, :origin

      def initialize(source:, target:, origin:)
        raise ArgumentError, "a package cannot depend on itself" if source == target

        unless ORIGINS.include?(origin)
          raise ArgumentError, "unknown dependency origin: #{origin.inspect}"
        end

        @source = source
        @target = target
        @origin = origin
        freeze
      end

      def ==(other)
        other.is_a?(self.class) && source == other.source && target == other.target
      end
      alias eql? ==

      def hash
        [source, target].hash
      end
    end
  end
end
