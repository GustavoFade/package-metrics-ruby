# frozen_string_literal: true

module PackageMetrics
  module Report
    module Html
      # Deterministic SVG coordinates of one package on the A × I plot. The
      # plot geometry is fixed so golden comparisons stay stable.
      class ChartPoint
        PLOT_LEFT = 80.0
        PLOT_TOP = 40.0
        PLOT_WIDTH = 520.0
        PLOT_HEIGHT = 520.0
        ROUNDING = 2
        SHAPES = { adequate: "circle", pain: "triangle", uselessness: "square" }.freeze

        attr_reader :x, :y, :shape

        def self.call(package)
          new(
            x_coordinate: coordinate(PLOT_LEFT + (package.instability * PLOT_WIDTH)),
            y_coordinate: coordinate(PLOT_TOP + ((1 - package.abstractness) * PLOT_HEIGHT)),
            shape: SHAPES.fetch(package.zone)
          )
        end

        def self.coordinate(value)
          value.round(ROUNDING)
        end
        private_class_method :coordinate

        def initialize(x_coordinate:, y_coordinate:, shape:)
          @x = x_coordinate
          @y = y_coordinate
          @shape = shape
          freeze
        end
      end
    end
  end
end
