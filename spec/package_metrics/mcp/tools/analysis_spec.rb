# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"

RSpec.describe PackageMetrics::Mcp::Tools::Analysis do
  subject(:tool) { described_class }

  let(:server_context) do
    instance_double(PackageMetrics::Mcp::Server::Context, working_directory: "/tmp/project",
                                                          logger: StringIO.new)
  end

  describe "the advertised tool" do
    it "uses the contract name and an agent-oriented description" do
      expect(tool.tool_name).to eq("analyze_project")
      expect(tool.description).to include("never executed")
      expect(tool.description).to include("paths")
    end

    it "advertises the analysis input schema" do
      schema = tool.input_schema_value.to_h

      expect(schema[:type]).to eq("object")
      expect(schema[:required]).to eq(["paths"])
      expect(schema[:additionalProperties]).to be(false)
      expect(schema[:properties].keys).to eq(
        %i[paths grouping exclude config threshold_distance threshold_afferent
           threshold_efferent fail_above_distance]
      )
    end

    it "declares the grouping enum, defaults, and the paths constraints" do
      properties = tool.input_schema_value.to_h[:properties]

      expect(properties[:paths][:minItems]).to eq(1)
      expect(properties[:grouping][:enum]).to eq(%w[namespace file class])
      expect(properties[:grouping][:default]).to eq("namespace")
      expect(properties[:fail_above_distance]).to include(minimum: 0, maximum: 1)
    end
  end

  describe ".call" do
    it "delegates to a service bound to the working directory" do
      service = instance_double(PackageMetrics::Mcp::Service)
      response = instance_double(MCP::Tool::Response)
      allow(PackageMetrics::Mcp::Service).to receive(:new).and_return(service)
      allow(service).to receive(:analyze).and_return(response)

      result = tool.call(paths: ["lib"], fail_above_distance: 0.7,
                         server_context: server_context)

      expect(PackageMetrics::Mcp::Service).to have_received(:new)
        .with(working_directory: "/tmp/project", logger: server_context.logger)
      expect(service).to have_received(:analyze)
        .with({ paths: ["lib"], fail_above_distance: 0.7 })
      expect(result).to eq(response)
    end
  end
end
