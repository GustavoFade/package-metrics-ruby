# frozen_string_literal: true

module PackageMetrics
  module Report
    # Human-readable terminal summary derived exclusively from AnalysisResult.
    class Summary
      HEADER_FORMAT = "%-27s %2s  %2s  %4s  %4s  %4s  %s"
      ROW_FORMAT = "%-27s %2d  %2d  %4.2f  %4.2f  %4.2f  %s"
      ISSUE_FORMAT = "  %d. %-24s D=%.4f  Ca=%d  Ce=%d"
      TOP_ISSUES = 5

      def self.call(result)
        new(result).call
      end

      def initialize(result)
        @result = result
      end

      def call
        [
          header_line,
          "",
          totals_line,
          "",
          table_header,
          *table_rows,
          "",
          "Top issues:",
          *issue_lines
        ].join("\n")
      end

      private

      def header_line
        "Analysis: #{@result.metadata.paths.join(', ')}  (grouping: #{@result.metadata.grouping})"
      end

      def totals_line
        overview = @result.overview
        format(
          "Packages: %d   Average distance: %.4f   Above threshold: %d   Skipped: %d",
          overview.package_count, overview.average_distance,
          overview.packages_above_distance, overview.skipped_file_count
        )
      end

      def table_header
        format(HEADER_FORMAT, "Package", "Ca", "Ce", "A", "I", "D", "Zone")
      end

      def table_rows
        @result.packages.map do |package|
          format(
            ROW_FORMAT,
            package.name, package.afferent_coupling, package.efferent_coupling,
            package.abstractness, package.instability, package.distance, package.zone
          )
        end
      end

      def issue_lines
        names = @result.ranking.first(TOP_ISSUES)
        return ["  (none)"] if names.empty?

        names.each_with_index.map { |name, index| issue_line(index, name) }
      end

      def issue_line(index, name)
        package = @result.package(name)
        format(
          ISSUE_FORMAT, index + 1, package.name, package.distance,
          package.afferent_coupling, package.efferent_coupling
        )
      end
    end
  end
end
