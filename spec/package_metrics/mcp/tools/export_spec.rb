# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "stringio"

RSpec.describe PackageMetrics::Mcp::Tools::Export do
  subject(:tool) { described_class }

  let(:server_context) do
    instance_double(PackageMetrics::Mcp::Server::Context, working_directory: "/tmp/project",
                                                          logger: StringIO.new)
  end

  describe "the advertised tool" do
    it "uses the contract name and describes the export behavior" do
      expect(tool.tool_name).to eq("export_report")
      expect(tool.description).to include("inline")
      expect(tool.description).to include("atomically")
    end

    it "advertises the export input schema" do
      schema = tool.input_schema_value.to_h

      expect(schema[:required]).to eq(%w[paths format])
      expect(schema[:additionalProperties]).to be(false)
      expect(schema[:properties].keys).to eq(
        %i[paths format grouping exclude config threshold_distance threshold_afferent
           threshold_efferent fail_above_distance output report_title]
      )
    end

    it "requires one of the four formats" do
      properties = tool.input_schema_value.to_h[:properties]

      expect(properties[:format][:enum]).to eq(%w[summary json csv html])
      expect(properties[:output][:minLength]).to eq(1)
      expect(properties[:report_title][:minLength]).to eq(1)
    end
  end

  describe ".call" do
    it "delegates to a service bound to the working directory" do
      service = instance_double(PackageMetrics::Mcp::Service)
      response = instance_double(MCP::Tool::Response)
      allow(PackageMetrics::Mcp::Service).to receive(:new).and_return(service)
      allow(service).to receive(:export).and_return(response)

      result = tool.call(paths: ["lib"], format: "json", output: "tmp/report.json",
                         server_context: server_context)

      expect(PackageMetrics::Mcp::Service).to have_received(:new)
        .with(working_directory: "/tmp/project", logger: server_context.logger)
      expect(service).to have_received(:export)
        .with({ paths: ["lib"], format: "json", output: "tmp/report.json" })
      expect(result).to eq(response)
    end
  end
end
