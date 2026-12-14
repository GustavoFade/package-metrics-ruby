# Contract — Public Ruby API

**Feature**: `003-html-report` | **Version**: 1.0

## `PackageMetrics::Report::HtmlExporter`

Pure function object in the `report` layer, consistent with `JsonExporter` and
`CsvExporter`.

```ruby
module PackageMetrics
  module Report
    class HtmlExporter
      # @param result [PackageMetrics::Report::AnalysisResult]
      # @param title [String, nil] report title; nil or empty uses the default
      # @return [String] a complete, self-contained HTML document (UTF-8)
      # @raise [ArgumentError] if result is not an AnalysisResult
      # @since 0.2.0
      def self.call(result, title: nil)
      end
    end
  end
end
```

### Behavior

- Renders the complete document described by
  [html-report.md](./html-report.md) from `result` only; no filesystem reads of
  the analyzed project, no clock, no environment access.
- Reads its own template assets from `lib/package_metrics/report/templates/`,
  resolved relative to the installed file, so the packaged gem works without
  external files.
- `title: nil` or `title: ""` uses
  `PackageMetrics — Architecture report: <paths joined by ", ">`.
- The same `result` and title always produce identical bytes.
- All dynamic text is escaped; the return value is a plain `String` (not frozen)
  so callers may write it directly.

### Example

```ruby
require "package_metrics"

result = PackageMetrics.analyze("lib")
html = PackageMetrics::Report::HtmlExporter.call(result)
File.write("tmp/architecture.html", html)

# with a custom title
html = PackageMetrics::Report::HtmlExporter.call(result, title: "Billing architecture")
```

### Non-goals

- The exporter does not write files or choose destinations; the CLI owns I/O.
- It does not read configuration; title and destination are resolved at the CLI
  edge.
- `Report::Payload` is an internal collaborator shared with `JsonExporter`; it
  is documented in `data-model.md` but is **not** part of the public API.
