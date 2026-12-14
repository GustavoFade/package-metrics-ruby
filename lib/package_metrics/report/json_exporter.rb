# frozen_string_literal: true

require "json"

require "package_metrics/report/payload"

module PackageMetrics
  module Report
    # Stable JSON export of the analysis result (schema version 1.0).
    class JsonExporter
      def self.call(result)
        JSON.pretty_generate(Payload.call(result))
      end
    end
  end
end
