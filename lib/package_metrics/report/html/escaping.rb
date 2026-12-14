# frozen_string_literal: true

require "json"

module PackageMetrics
  module Report
    module Html
      # Escaping helpers for the generated document: HTML text/attribute
      # escaping and script-safe JSON embedding.
      module Escaping
        HTML_ESCAPES = {
          "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", '"' => "&quot;", "'" => "&#39;"
        }.freeze
        HTML_PATTERN = /[&<>"']/
        SCRIPT_ESCAPES = {
          "<" => "\\u003c", ">" => "\\u003e", "&" => "\\u0026",
          " " => "\\u2028", " " => "\\u2029"
        }.freeze
        SCRIPT_PATTERN = /[<>&  ]/

        module_function

        # Escapes a value for HTML text or attribute context.
        #
        # @param value [Object, nil]
        # @return [String] the escaped text; `nil` becomes an empty string
        # @since 0.2.0
        def escape(value)
          value.to_s.gsub(HTML_PATTERN, HTML_ESCAPES)
        end

        # Serializes a payload as compact JSON that is safe to embed inside a
        # `<script>` element while preserving the decoded values.
        #
        # @param payload [Object]
        # @return [String] compact, script-safe JSON
        # @since 0.2.0
        def json_script(payload)
          JSON.generate(payload).gsub(SCRIPT_PATTERN, SCRIPT_ESCAPES)
        end
      end
    end
  end
end
