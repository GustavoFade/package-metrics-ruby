# frozen_string_literal: true

module PackageMetrics
  module Graph
    # Immutable package with Martin's metrics derived from its counts and
    # couplings. Dependencies and dependents are sorted package names.
    class Package
      ROUNDING = 4
      ZONE_DISTANCE_THRESHOLD = 0.7
      ZONE_MIDPOINT = 0.5

      attr_reader :name, :type_count, :abstract_type_count, :afferent_coupling,
                  :efferent_coupling, :abstractness, :instability, :distance, :zone,
                  :dependencies, :dependents

      def initialize(
        name:, type_count:, abstract_type_count:, afferent_coupling:, efferent_coupling:,
        dependencies: [], dependents: []
      )
        @name = name
        @type_count = type_count
        @abstract_type_count = abstract_type_count
        @afferent_coupling = afferent_coupling
        @efferent_coupling = efferent_coupling
        @dependencies = sorted_list(dependencies)
        @dependents = sorted_list(dependents)

        validate!
        derive_metrics!
        freeze
      end

      def self.abstractness_for(type_count:, abstract_type_count:)
        raise ArgumentError, "type count must be positive" unless type_count.positive?

        abstract_type_count.fdiv(type_count).round(ROUNDING)
      end

      def self.instability_for(afferent_coupling:, efferent_coupling:)
        total = afferent_coupling + efferent_coupling
        return 0.0 if total.zero?

        efferent_coupling.fdiv(total).round(ROUNDING)
      end

      def self.distance_for(abstractness:, instability:)
        (abstractness + instability - 1).abs.round(ROUNDING)
      end

      def self.zone_for(abstractness:, instability:, distance:)
        return :adequate if distance < ZONE_DISTANCE_THRESHOLD
        return :pain if abstractness < ZONE_MIDPOINT && instability < ZONE_MIDPOINT
        return :uselessness if abstractness >= ZONE_MIDPOINT && instability >= ZONE_MIDPOINT

        :adequate
      end

      private

      def validate!
        raise ArgumentError, "type count must be positive" unless @type_count.positive?
        unless @abstract_type_count.between?(0, @type_count)
          raise ArgumentError, "abstract type count out of range"
        end
        raise ArgumentError, "couplings must be non-negative" if negative_coupling?
        raise ArgumentError, "a package cannot depend on itself" if lists_include_self?
      end

      def negative_coupling?
        @afferent_coupling.negative? || @efferent_coupling.negative?
      end

      def lists_include_self?
        @dependencies.include?(@name) || @dependents.include?(@name)
      end

      def derive_metrics!
        @abstractness = self.class.abstractness_for(
          type_count: @type_count, abstract_type_count: @abstract_type_count
        )
        @instability = self.class.instability_for(
          afferent_coupling: @afferent_coupling, efferent_coupling: @efferent_coupling
        )
        @distance = self.class.distance_for(
          abstractness: @abstractness, instability: @instability
        )
        @zone = self.class.zone_for(
          abstractness: @abstractness, instability: @instability, distance: @distance
        )
      end

      def sorted_list(names)
        names.map(&:to_s).sort.freeze
      end
    end
  end
end
