# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "tmpdir"

RSpec.describe "MCP export parity" do
  let(:root) { McpServerHelpers::ROOT }
  let(:exporters) do
    {
      "summary" => PackageMetrics::Report::Summary,
      "json" => PackageMetrics::Report::JsonExporter,
      "csv" => PackageMetrics::Report::CsvExporter,
      "html" => PackageMetrics::Report::HtmlExporter
    }
  end

  def result_of(response)
    response.fetch("result") { raise "missing result in #{response.inspect}" }
  end

  def expected_artifact(result, format, exporters)
    exporter = exporters.fetch(format)
    format == "html" ? exporter.call(result, title: nil) : exporter.call(result)
  end

  def export(client, path, format, extra = {})
    result_of(
      client.call_tool(name: "export_report",
                       arguments: { paths: [path], format: format }.merge(extra))
    )
  end

  %w[clean_layers cyclic_dependencies].each do |fixture|
    it "renders byte-identical artifacts for #{fixture}" do
      client = stdio_client(working_directory: root)
      begin
        client.connect
        path = "spec/fixtures/projects/#{fixture}/lib"
        result = PackageMetrics.analyze([path], root: root,
                                                config: PackageMetrics::Configuration.default)
        artifacts = exporters.each_key.to_h do |format|
          [format, export(client, path, format)["content"].first["text"]]
        end

        artifacts.each do |format, artifact|
          expect(artifact).to eq(expected_artifact(result, format, exporters))
        end
        expect(artifacts["html"]).not_to match(%r{https?://})
      ensure
        client.transport.close
      end
    end
  end

  it "returns identical results for identical calls" do
    client = stdio_client(working_directory: root)
    begin
      client.connect
      path = "spec/fixtures/projects/clean_layers/lib"
      first = result_of(
        client.call_tool(name: "analyze_project", arguments: { paths: [path] })
      )
      second = result_of(
        client.call_tool(name: "analyze_project", arguments: { paths: [path] })
      )

      expect(second["structuredContent"]).to eq(first["structuredContent"])
      expect(second["content"]).to eq(first["content"])
    ensure
      client.transport.close
    end
  end

  it "writes the same bytes the CLI exporter produces" do
    client = stdio_client(working_directory: root)
    begin
      client.connect
      path = "spec/fixtures/projects/clean_layers/lib"
      result = PackageMetrics.analyze([path], root: root,
                                              config: PackageMetrics::Configuration.default)

      Dir.mktmpdir do |directory|
        destination = File.join(directory, "report.csv")
        response = export(client, path, "csv", output: destination)
        expected = PackageMetrics::Report::CsvExporter.call(result)

        expect(File.read(destination)).to eq(expected)
        expect(response["structuredContent"]).to include(
          "format" => "csv", "destination" => destination,
          "byte_size" => expected.bytesize
        )
      end
    ensure
      client.transport.close
    end
  end
end
