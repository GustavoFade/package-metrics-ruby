# frozen_string_literal: true

require "erb"

require "package_metrics/report/analysis_result"
require "package_metrics/report/html/escaping"
require "package_metrics/report/html/view"

module PackageMetrics
  module Report
    # Renders the self-contained HTML report from an AnalysisResult. Pure
    # result-to-string function: the CLI owns the destination and the title is
    # resolved at the edge.
    class HtmlExporter
      TEMPLATE_DIRECTORY = File.join(__dir__, "templates")
      TEMPLATE_FILE = "report.html.erb"
      CSS_FILE = "report.css"
      JS_FILE = "report.js"
      TRIM_MODE = "-"

      # @param result [PackageMetrics::Report::AnalysisResult]
      # @param title [String, nil] report title; nil or empty uses the default
      # @return [String] a complete, self-contained HTML document
      # @raise [ArgumentError] if result is not an AnalysisResult
      # @since 0.2.0
      def self.call(result, title: nil)
        new(result, title: title).render
      end

      def initialize(result, title:)
        unless result.is_a?(AnalysisResult)
          raise ArgumentError, "expected a PackageMetrics::Report::AnalysisResult"
        end

        @view = Html::View.new(result, title: title)
      end

      # Renders the template with the view model in scope.
      #
      # @return [String]
      # @since 0.2.0
      def render
        ERB.new(asset(TEMPLATE_FILE), trim_mode: TRIM_MODE).result(binding)
      end

      private

      attr_reader :view

      def h(value)
        Html::Escaping.escape(value)
      end

      def css
        asset(CSS_FILE)
      end

      def js
        asset(JS_FILE)
      end

      def asset(name)
        File.read(File.join(TEMPLATE_DIRECTORY, name))
      end
    end
  end
end
