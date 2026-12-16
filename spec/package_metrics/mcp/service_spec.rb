# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "stringio"

RSpec.describe PackageMetrics::Mcp::Service do
  subject(:service) { described_class.new(working_directory: working_directory, logger: logger) }

  let(:logger) { StringIO.new }
  let(:working_directory) { project_fixture("clean_layers").to_s }

  describe "#analyze" do
    it "returns the schema payload plus the mcp envelope" do
      response = service.analyze(paths: ["lib"], fail_above_distance: 0.7)
      structured = response.structured_content

      expect(structured["schema_version"]).to eq("1.0")
      expect(structured["packages"].map { |package| package["name"] })
        .to include("CleanLayers::Domain")
      expect(structured.dig("mcp", "gate")).to include(
        "configured" => true, "threshold" => 0.7, "violated" => false
      )
      expect(response).not_to be_error
    end

    it "renders the terminal summary as text content" do
      response = service.analyze(paths: ["lib"])

      expect(response.content.first[:text]).to include("Packages: 4")
      expect(response.content.first[:text]).to include("CleanLayers::Domain")
    end

    it "succeeds with zero packages when exclusions empty the scope" do
      with_temporary_project("lib/example.rb" => "module Example\nend\n") do |directory|
        response = described_class.new(working_directory: directory, logger: logger)
                                  .analyze(paths: ["lib"], exclude: ["**/*.rb"])
        structured = response.structured_content

        expect(response).not_to be_error
        expect(structured.dig("overview", "package_count")).to eq(0)
        expect(structured["packages"]).to eq([])
      end
    end

    it "honors a configuration-file distance gate and reports it as data" do
      with_temporary_project(
        "lib/alpha.rb" => "class Alpha\nend\n",
        ".package_metrics.yml" => "fail_above_distance: 0.6\n"
      ) do |directory|
        response = described_class.new(working_directory: directory, logger: logger)
                                  .analyze(paths: ["lib"], grouping: "file")
        gate = response.structured_content.dig("mcp", "gate")

        expect(gate).to include("configured" => true, "threshold" => 0.6,
                                "violated" => true)
        expect(gate["packages_above_distance"]).to include("lib/alpha.rb")
        expect(response.content.first[:text]).to include("Distance gate: FAILED at 0.6")
      end
    end

    it "surfaces configuration warnings in the envelope" do
      with_temporary_project(
        "lib/example.rb" => "module Example\nend\n",
        ".package_metrics.yml" => "mystery: true\n"
      ) do |directory|
        response = described_class.new(working_directory: directory, logger: logger)
                                  .analyze(paths: ["lib"])

        expect(response.structured_content.dig("mcp", "warnings"))
          .to eq(["unknown configuration key: mystery"])
        expect(response.content.first[:text]).to include("Warnings:")
      end
    end

    it "maps a non-Ruby path to invalid_path" do
      with_temporary_project("README.md" => "# Readme\n") do |directory|
        response = described_class.new(working_directory: directory, logger: logger)
                                  .analyze(paths: ["README.md"])

        expect(response).to be_error
        expect(response.structured_content.dig("error", "code")).to eq("invalid_path")
        expect(response.structured_content.dig("error", "message")).to include("README.md")
      end
    end

    it "never executes the analyzed code" do
      with_temporary_project(
        "lib/explosive.rb" => "raise \"executed at load\"\nmodule Explosive\nend\n"
      ) do |directory|
        response = described_class.new(working_directory: directory, logger: logger)
                                  .analyze(paths: ["lib"])

        expect(response).not_to be_error
        expect(response.content.first[:text]).to include("Packages:")
        expect(logger.string).not_to include("executed at load")
      end
    end

    it "maps an invalid argument to invalid_request with the parameter" do
      response = service.analyze(paths: ["lib"], grouping: "module")

      expect(response).to be_error
      expect(response.structured_content.dig("error", "code")).to eq("invalid_request")
      expect(response.structured_content.dig("error", "parameter")).to eq("grouping")
      expect(response.structured_content.dig("error", "message"))
        .to eq("grouping must be one of namespace, file, class")
    end

    it "logs one outcome line per call with the tool name and result" do
      service.analyze(paths: ["lib"])
      service.analyze(paths: ["missing.rb"])

      expect(logger.string).to include("tool=analyze_project outcome=ok")
      expect(logger.string).to include("tool=analyze_project outcome=error code=invalid_path")
    end

    it "maps unexpected failures to a generic internal_error without a stack trace" do
      allow(PackageMetrics).to receive(:analyze).and_raise(RuntimeError, "boom")

      response = service.analyze(paths: ["lib"])

      expect(response).to be_error
      expect(response.structured_content.dig("error", "code")).to eq("internal_error")
      expect(response.content.first[:text]).not_to include("boom")
      expect(response.content.first[:text]).not_to include("from ")
      expect(logger.string).to include("RuntimeError")
      expect(logger.string).to include("boom")
    end
  end

  describe "#export" do
    def cli_result
      PackageMetrics.analyze(["lib"], root: working_directory,
                                      config: PackageMetrics::Configuration.default)
    end

    it "returns the summary inline with its metadata" do
      response = service.export(paths: ["lib"], format: "summary")

      expect(response.content.first[:text]).to eq(PackageMetrics::Report::Summary.call(cli_result))
      expect(response.structured_content).to eq(
        "format" => "summary", "media_type" => "text/plain",
        "destination" => nil, "byte_size" => response.content.first[:text].bytesize
      )
    end

    it "returns byte-identical JSON, CSV, and HTML inline" do
      json = service.export(paths: ["lib"], format: "json")
      csv = service.export(paths: ["lib"], format: "csv")
      html = service.export(paths: ["lib"], format: "html")
      result = cli_result

      expect(json.content.first[:text]).to eq(PackageMetrics::Report::JsonExporter.call(result))
      expect(csv.content.first[:text]).to eq(PackageMetrics::Report::CsvExporter.call(result))
      expect(html.content.first[:text]).to eq(PackageMetrics::Report::HtmlExporter.call(result))
      expect(html.structured_content["media_type"]).to eq("text/html")
    end

    it "writes the artifact to a destination and reports its size" do
      Dir.mktmpdir do |directory|
        destination = File.join(directory, "nested", "report.json")
        response = service.export(paths: ["lib"], format: "json", output: destination)
        expected = PackageMetrics::Report::JsonExporter.call(cli_result)

        expect(File.read(destination)).to eq(expected)
        expect(response.structured_content).to include(
          "format" => "json", "destination" => destination,
          "byte_size" => expected.bytesize
        )
        expect(response.content.first[:text])
          .to eq("Wrote json report to #{destination} (#{expected.bytesize} bytes).")
      end
    end

    it "treats '-' as inline output" do
      response = service.export(paths: ["lib"], format: "json", output: "-")

      expect(response.structured_content["destination"]).to be_nil
    end

    it "applies the tool report title to HTML" do
      response = service.export(paths: ["lib"], format: "html", report_title: "Tool title")

      expect(response.content.first[:text]).to include("<title>Tool title</title>")
    end

    it "falls back to the configuration report title" do
      with_temporary_project(
        "lib/example.rb" => "module Example\nend\n",
        ".package_metrics.yml" => "paths:\n  - lib\nreport:\n  title: Config title\n"
      ) do |directory|
        response = described_class.new(working_directory: directory, logger: logger)
                                  .export(paths: ["lib"], format: "html")

        expect(response.content.first[:text]).to include("<title>Config title</title>")
      end
    end

    it "maps an unwritable destination to write_error" do
      with_temporary_project do |directory|
        blocker = File.join(directory, "blocker")
        File.write(blocker, "not a directory")

        response = described_class.new(working_directory: directory, logger: logger)
                                  .export(paths: ["lib"], format: "json",
                                          output: File.join(blocker, "report.json"))

        expect(response).to be_error
        expect(response.structured_content.dig("error", "code")).to eq("write_error")
        expect(response.structured_content.dig("error", "message")).to include("cannot write")
      end
    end

    it "returns large HTML inline and can write it instead" do
      with_temporary_project(large_project_files) do |directory|
        exporter = described_class.new(working_directory: directory, logger: logger)
        inline = exporter.export(paths: ["lib"], format: "html", grouping: "file")
        html = inline.content.first[:text]

        expect(html.bytesize).to be > 50_000
        expect(html).to start_with("<!doctype html>")

        destination = File.join(directory, "report.html")
        writer = described_class.new(working_directory: directory, logger: logger)
        written = writer.export(paths: ["lib"], format: "html", grouping: "file",
                                output: destination)

        expect(File.read(destination)).to eq(html)
        expect(written.structured_content["byte_size"]).to eq(html.bytesize)
      end
    end
  end

  def large_project_files
    (1..300).to_h do |index|
      ["lib/generated/package_#{index}.rb",
       "module Generated::Package#{index}\n  VALUE = #{index}\nend\n"]
    end
  end
end
