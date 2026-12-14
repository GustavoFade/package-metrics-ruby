# frozen_string_literal: true

require "package_metrics/report/html/chart_point"

module PackageMetrics
  module Report
    module Html
      # Presentation of one package for the metrics table, the main-sequence
      # diagram, and the details section. Values stay raw; formatting and
      # escaping happen at render time.
      class PackageView
        ZONES = {
          pain: { label: "Pain", symbol: "▲" },
          uselessness: { label: "Uselessness", symbol: "■" },
          adequate: { label: "Adequate", symbol: "●" }
        }.freeze
        STATUS_LABELS = {
          ok: "OK", exceeded: "Exceeded", not_configured: "Not configured"
        }.freeze
        STATUS_SYMBOLS = { ok: "✓", exceeded: "✗", not_configured: "–" }.freeze
        STATUS_METRICS = %i[distance afferent efferent].freeze
        METRIC_LABELS = { distance: "D", afferent: "Ca", efferent: "Ce" }.freeze
        ID_FORMAT = "pkg-%04d"
        CELL_DECIMALS = 2
        FULL_DECIMALS = 4

        attr_reader :package, :id, :point, :dependencies, :dependents

        def self.id_for(index)
          format(ID_FORMAT, index + 1)
        end

        def initialize(package, index:, statuses: {}, name_to_id: {})
          @package = package
          @id = self.class.id_for(index)
          @statuses = statuses
          @name_to_id = name_to_id
          @point = ChartPoint.call(package)
          @dependencies = links(package.dependencies)
          @dependents = links(package.dependents)
          freeze
        end

        def name
          package.name
        end

        def type_count
          package.type_count
        end

        def abstract_type_count
          package.abstract_type_count
        end

        def afferent_coupling
          package.afferent_coupling
        end

        def efferent_coupling
          package.efferent_coupling
        end

        def abstractness
          package.abstractness
        end

        def instability
          package.instability
        end

        def distance
          package.distance
        end

        def zone
          package.zone
        end

        def zone_label
          ZONES.fetch(zone)[:label]
        end

        def zone_symbol
          ZONES.fetch(zone)[:symbol]
        end

        def abstractness_text
          format_cell(abstractness)
        end

        def instability_text
          format_cell(instability)
        end

        def distance_text
          format_cell(distance)
        end

        def abstractness_full
          format_full(abstractness)
        end

        def instability_full
          format_full(instability)
        end

        def distance_full
          format_full(distance)
        end

        def status_metrics
          STATUS_METRICS
        end

        def status_for(metric)
          @statuses[metric]
        end

        def status_key(metric)
          status_for(metric)&.status || :not_configured
        end

        def status_label(metric)
          STATUS_LABELS.fetch(status_key(metric))
        end

        def status_symbol(metric)
          STATUS_SYMBOLS.fetch(status_key(metric))
        end

        def metric_label(metric)
          METRIC_LABELS.fetch(metric)
        end

        def distance_exceeded?
          status_key(:distance) == :exceeded
        end

        private

        def links(names)
          names.map { |name| { name: name, id: @name_to_id[name] } }
        end

        def format_cell(value)
          format("%.#{CELL_DECIMALS}f", value)
        end

        def format_full(value)
          format("%.#{FULL_DECIMALS}f", value)
        end
      end
    end
  end
end
