# frozen_string_literal: true

require "package_metrics/report/html/escaping"
require "package_metrics/report/html/package_view"
require "package_metrics/report/html/scatter_plot"
require "package_metrics/report/overview"
require "package_metrics/report/payload"

module PackageMetrics
  module Report
    module Html
      # Presentation model for the ERB template: every value the document
      # renders, derived from one AnalysisResult without recalculating metrics.
      class View
        DEFAULT_TITLE_PREFIX = "PackageMetrics — Architecture report: "
        RANKING_LIMIT = 10
        NOT_CONFIGURED = "not configured"
        NOT_SET = "not set"
        NO_EXCLUDES = "none"
        OVERVIEW_DECIMALS = 4

        attr_reader :result, :title, :packages, :ranking, :skipped_files, :thresholds

        def initialize(result, title: nil)
          @result = result
          @title = effective_title(title)
          @views_by_name = {}
          @packages = build_packages
          @ranking = build_ranking
          @skipped_files = result.skipped_files
          @thresholds = result.metadata.thresholds
        end

        def paths_text
          result.metadata.paths.join(", ")
        end

        def grouping
          result.metadata.grouping.to_s
        end

        def metadata_rows
          metadata = result.metadata
          [
            ["Analyzed paths", paths_text],
            ["Grouping", grouping],
            ["Excluded paths", excludes_text(metadata)],
            *threshold_rows(metadata),
            ["Distance gate", display_gate(metadata.fail_above_distance)],
            ["Tool version", result.tool_version],
            ["Data schema", result.schema_version]
          ]
        end

        def overview
          {
            package_count: result.overview.package_count,
            average_distance: format("%.#{OVERVIEW_DECIMALS}f", result.overview.average_distance),
            packages_above_distance: result.overview.packages_above_distance,
            skipped_file_count: result.overview.skipped_file_count,
            zone_counts: result.overview.zone_counts
          }
        end

        def zone_legend
          Overview::ZONES.map do |zone|
            entry = PackageView::ZONES.fetch(zone)
            { key: zone, label: entry[:label], symbol: entry[:symbol],
              count: result.overview.zone_counts.fetch(zone) }
          end
        end

        def status_legend
          PackageView::STATUS_LABELS.map do |key, label|
            { key: key, label: label, symbol: PackageView::STATUS_SYMBOLS.fetch(key) }
          end
        end

        def any_packages?
          !packages.empty?
        end

        def scatter_plot
          @scatter_plot ||= ScatterPlot.new(packages)
        end

        def embedded_json
          Escaping.json_script(Payload.call(result))
        end

        private

        def effective_title(title)
          text = title.to_s
          text.empty? ? "#{DEFAULT_TITLE_PREFIX}#{paths_text}" : text
        end

        def build_packages
          statuses = status_index
          result.packages.each_with_index.map do |package, index|
            view = PackageView.new(
              package,
              index: index,
              statuses: statuses.fetch(package.name, {}),
              name_to_id: name_to_id
            )
            @views_by_name[package.name] = view
            view
          end.freeze
        end

        def name_to_id
          @name_to_id ||= result.packages.each_with_index.to_h do |package, index|
            [package.name, PackageView.id_for(index)]
          end
        end

        def status_index
          result.threshold_statuses.group_by(&:package_name).transform_values do |statuses|
            statuses.to_h { |status| [status.metric, status] }
          end
        end

        def build_ranking
          result.ranking.first(RANKING_LIMIT).map { |name| @views_by_name.fetch(name) }.freeze
        end

        def display_threshold(value)
          value.nil? ? NOT_CONFIGURED : value.to_s
        end

        def excludes_text(metadata)
          metadata.excludes.empty? ? NO_EXCLUDES : metadata.excludes.join(", ")
        end

        def threshold_rows(metadata)
          [
            ["Distance threshold", display_threshold(metadata.thresholds[:distance])],
            ["Afferent threshold (Ca)", display_threshold(metadata.thresholds[:afferent])],
            ["Efferent threshold (Ce)", display_threshold(metadata.thresholds[:efferent])]
          ]
        end

        def display_gate(value)
          value.nil? ? NOT_SET : "fail above #{value}"
        end
      end
    end
  end
end
