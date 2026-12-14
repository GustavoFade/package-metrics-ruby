# frozen_string_literal: true

require "package_metrics/report/html/chart_point"
require "package_metrics/report/html/escaping"

module PackageMetrics
  module Report
    module Html
      # Deterministic inline SVG for the A × I main sequence: axes, the main
      # sequence, the zone boundaries, shaded corners, and one marker per
      # package.
      class ScatterPlot
        VIEWBOX = "0 0 640 640"
        PLOT_BOTTOM = ChartPoint::PLOT_TOP + ChartPoint::PLOT_HEIGHT
        PLOT_RIGHT = ChartPoint::PLOT_LEFT + ChartPoint::PLOT_WIDTH
        PLOT_CENTER_X = ChartPoint::PLOT_LEFT + (ChartPoint::PLOT_WIDTH / 2)
        TICKS = [0.0, 0.5, 1.0].freeze
        MAIN_SEQUENCE_SUM = 1.0
        PAIN_LIMIT = 0.3
        USELESSNESS_LIMIT = 1.7
        MARKER_RADIUS = 5
        MARKER_HALF = 5
        MARKER_SIZE = 10
        TRIANGLE_HEIGHT = 6
        TRIANGLE_HALF = 6
        X_LABEL_Y = 620
        Y_LABEL_X = 24
        Y_LABEL_CENTER = 300
        TICK_LABEL_X = 72
        TICK_LABEL_Y = 580
        COORDINATE_FORMAT = "%.2f"
        TICK_FORMAT = "%.1f"

        def self.call(packages)
          new(packages).to_s
        end

        def initialize(packages)
          @packages = packages
        end

        def to_s
          ([root_open, title, description] + zones + axes + boundaries + markers +
            [root_close]).join("\n")
        end

        private

        def root_open
          '<svg id="scatter-plot" class="scatter-plot" role="img" ' \
            'aria-labelledby="scatter-title" aria-describedby="scatter-desc" ' \
            "viewBox=\"#{VIEWBOX}\">"
        end

        def title
          '<title id="scatter-title">A × I main sequence</title>'
        end

        def description
          '<desc id="scatter-desc">Packages plotted by instability on the ' \
            "horizontal axis and abstractness on the vertical axis. The solid " \
            "line is the main sequence A + I = 1. Dashed lines bound the zone " \
            "of pain (A + I ≤ 0.3) and the zone of uselessness (A + I ≥ 1.7)." \
            "</desc>"
        end

        def root_close
          "</svg>"
        end

        def zones
          [
            zone_group("plot-zone-pain", [[0.0, 0.0], [PAIN_LIMIT, 0.0], [0.0, PAIN_LIMIT]]),
            zone_group(
              "plot-zone-uselessness",
              [[1.0, 1.0], [USELESSNESS_LIMIT - 1, 1.0], [1.0, USELESSNESS_LIMIT - 1]]
            )
          ]
        end

        def zone_group(css_class, pairs)
          "<g class=\"plot-zone #{css_class}\"><polygon points=\"#{data_points(pairs)}\" /></g>"
        end

        def axes
          [
            axis_line(ChartPoint::PLOT_LEFT, PLOT_BOTTOM, PLOT_RIGHT, PLOT_BOTTOM),
            axis_line(ChartPoint::PLOT_LEFT, PLOT_BOTTOM, ChartPoint::PLOT_LEFT, ChartPoint::PLOT_TOP),
            tick_labels,
            axis_labels
          ].flatten
        end

        def axis_line(x_start, y_start, x_end, y_end)
          "<line class=\"axis\" x1=\"#{coordinate(x_start)}\" y1=\"#{coordinate(y_start)}\" " \
            "x2=\"#{coordinate(x_end)}\" y2=\"#{coordinate(y_end)}\" />"
        end

        def tick_labels
          TICKS.flat_map do |tick|
            label = format(TICK_FORMAT, tick)
            [
              "<text class=\"tick\" x=\"#{x_coordinate(tick)}\" " \
              "y=\"#{TICK_LABEL_Y}\">#{label}</text>",
              "<text class=\"tick\" x=\"#{TICK_LABEL_X}\" " \
              "y=\"#{y_coordinate(tick)}\" text-anchor=\"end\">#{label}</text>"
            ]
          end
        end

        def axis_labels
          [
            "<text class=\"axis-label\" x=\"#{PLOT_CENTER_X}\" y=\"#{X_LABEL_Y}\" " \
            "text-anchor=\"middle\">I (Instability)</text>",
            "<text class=\"axis-label\" x=\"#{Y_LABEL_X}\" y=\"#{Y_LABEL_CENTER}\" " \
            "text-anchor=\"middle\" " \
            "transform=\"rotate(-90 #{Y_LABEL_X} #{Y_LABEL_CENTER})\">" \
            "A (Abstractness)</text>"
          ]
        end

        def boundaries
          [
            boundary_line("main-sequence", MAIN_SEQUENCE_SUM, dashed: false),
            boundary_line("zone-boundary", PAIN_LIMIT, dashed: true),
            boundary_line("zone-boundary", USELESSNESS_LIMIT, dashed: true)
          ]
        end

        def boundary_line(css_class, sum, dashed:)
          first, second = boundary_points(sum)
          dash = dashed ? ' stroke-dasharray="6 4"' : ""
          "<line class=\"#{css_class}\" x1=\"#{first[0]}\" y1=\"#{first[1]}\" " \
            "x2=\"#{second[0]}\" y2=\"#{second[1]}\"#{dash} />"
        end

        def boundary_points(sum)
          pairs = if sum <= 1.0
                    [[0.0, sum], [sum, 0.0]]
                  else
                    [[sum - 1.0, 1.0], [1.0, sum - 1.0]]
                  end
          pairs.map do |instability, abstractness|
            [x_coordinate(instability), y_coordinate(abstractness)]
          end
        end

        def markers
          @packages.map { |package| marker(package) }
        end

        def marker(package)
          [
            "<a class=\"chart-point zone-#{package.zone}\" href=\"##{package.id}\" " \
            "data-package=\"#{package.id}\">",
            "<title>#{title_text(package)}</title>",
            marker_shape(package.point),
            "</a>"
          ].join
        end

        def title_text(package)
          text = "#{package.name} — A #{package.abstractness_full}, " \
                 "I #{package.instability_full}, D #{package.distance_full}, " \
                 "Ca #{package.afferent_coupling}, Ce #{package.efferent_coupling}, " \
                 "#{package.zone_label}"
          Escaping.escape(text)
        end

        def marker_shape(point)
          case point.shape
          when "circle" then circle(point)
          when "triangle" then triangle(point)
          else square(point)
          end
        end

        def circle(point)
          "<circle cx=\"#{coordinate(point.x)}\" cy=\"#{coordinate(point.y)}\" " \
            "r=\"#{MARKER_RADIUS}\" />"
        end

        def triangle(point)
          top = [point.x, point.y - TRIANGLE_HEIGHT]
          left = [point.x - TRIANGLE_HALF, point.y + TRIANGLE_HALF]
          right = [point.x + TRIANGLE_HALF, point.y + TRIANGLE_HALF]
          "<polygon points=\"#{pixel_points([top, left, right])}\" />"
        end

        def square(point)
          "<rect x=\"#{coordinate(point.x - MARKER_HALF)}\" " \
            "y=\"#{coordinate(point.y - MARKER_HALF)}\" width=\"#{MARKER_SIZE}\" " \
            "height=\"#{MARKER_SIZE}\" />"
        end

        def data_points(pairs)
          pairs.map do |instability, abstractness|
            "#{x_coordinate(instability)},#{y_coordinate(abstractness)}"
          end.join(" ")
        end

        def pixel_points(pairs)
          pairs.map { |x, y| "#{coordinate(x)},#{coordinate(y)}" }.join(" ")
        end

        def x_coordinate(instability)
          coordinate(ChartPoint::PLOT_LEFT + (instability * ChartPoint::PLOT_WIDTH))
        end

        def y_coordinate(abstractness)
          coordinate(ChartPoint::PLOT_TOP + ((1 - abstractness) * ChartPoint::PLOT_HEIGHT))
        end

        def coordinate(value)
          format(COORDINATE_FORMAT, value)
        end
      end
    end
  end
end
