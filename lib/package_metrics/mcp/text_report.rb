# frozen_string_literal: true

require "package_metrics/report/summary"

module PackageMetrics
  module Mcp
    # Human-readable analysis text: the terminal summary, followed by
    # configuration warnings and the distance-gate outcome when present.
    class TextReport
      WARNINGS_HEADER = "Warnings:"
      GATE_PASSED = "Distance gate: passed at %s."
      GATE_FAILED = "Distance gate: FAILED at %s. Packages above distance: %s."

      # @param result [PackageMetrics::Report::AnalysisResult]
      # @param warnings [Array<String>] configuration warnings in order
      # @param gate [Gate, nil]
      # @return [String]
      # @since 0.3.0
      def self.call(result, warnings: [], gate: nil)
        sections = [Report::Summary.call(result)]
        sections << warnings_section(warnings) if warnings.any?
        sections << gate_line(gate) if gate&.configured?
        sections.join("\n\n")
      end

      def self.warnings_section(warnings)
        ([WARNINGS_HEADER] + warnings.map { |warning| "- #{warning}" }).join("\n")
      end
      private_class_method :warnings_section

      def self.gate_line(gate)
        format(gate.violated? ? GATE_FAILED : GATE_PASSED,
               gate.threshold, gate.packages_above_distance.join(", "))
      end
      private_class_method :gate_line
    end
  end
end
