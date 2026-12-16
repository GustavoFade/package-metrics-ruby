# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "stringio"

RSpec.describe PackageMetrics::Mcp::Server do
  subject(:server) do
    described_class.build(working_directory: "/tmp/project", logger: logger, tools: tools)
  end

  let(:logger) { StringIO.new }
  let(:tools) { [] }

  describe ".build" do
    it "advertises the product identity and version" do
      expect(server.name).to eq("package-metrics")
      expect(server.title).to eq("PackageMetrics")
      expect(server.version).to eq(PackageMetrics::VERSION)
      expect(server.instructions).to include("analyze_project")
    end

    it "registers the supplied tools" do
      tool = Class.new(MCP::Tool) do
        tool_name "sample_tool"
        description "A sample tool"
      end

      built = described_class.build(working_directory: "/tmp/project", tools: [tool])

      expect(built.tools.keys).to include("sample_tool")
    end

    it "exposes the working directory to tool handlers" do
      context = server.server_context

      expect(context.working_directory).to eq("/tmp/project")
      expect(context.logger).to eq(logger)
    end

    it "reports SDK exceptions to the supplied logger" do
      server.configuration.exception_reporter.call(RuntimeError.new("boom"), {})

      expect(logger.string).to include("mcp error: RuntimeError: boom")
    end
  end
end
