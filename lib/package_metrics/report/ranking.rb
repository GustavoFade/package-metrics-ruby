# frozen_string_literal: true

module PackageMetrics
  module Report
    # Deterministic issue ordering: distance desc, coupling desc, name asc.
    class Ranking
      def self.call(packages)
        packages
          .sort_by do |package|
            [
              -package.distance,
              -(package.afferent_coupling + package.efferent_coupling),
              package.name
            ]
          end
          .map(&:name)
      end
    end
  end
end
