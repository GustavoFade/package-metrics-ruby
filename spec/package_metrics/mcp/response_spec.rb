# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"

RSpec.describe PackageMetrics::Mcp::Response do
  describe ".analysis" do
    subject(:response) do
      described_class.analysis(structured_content: { "schema_version" => "1.0" }, text: "Summary")
    end

    it "returns the summary as text content" do
      expect(response.content).to eq([{ type: "text", text: "Summary" }])
    end

    it "carries the structured payload" do
      expect(response.structured_content).to eq("schema_version" => "1.0")
      expect(response).not_to be_error
    end
  end

  describe ".inline_export" do
    subject(:response) do
      described_class.inline_export(
        format: :json, media_type: "application/json", content: "{}", byte_size: 2
      )
    end

    it "returns the artifact as text content" do
      expect(response.content).to eq([{ type: "text", text: "{}" }])
    end

    it "reports the artifact metadata without a destination" do
      expect(response.structured_content).to eq(
        "format" => "json", "media_type" => "application/json",
        "destination" => nil, "byte_size" => 2
      )
    end
  end

  describe ".written_export" do
    subject(:response) do
      described_class.written_export(
        format: :html, media_type: "text/html", destination: "tmp/report.html",
        byte_size: 2048
      )
    end

    it "confirms the destination and size" do
      expect(response.content).to eq(
        [{ type: "text",
           text: "Wrote html report to tmp/report.html (2048 bytes)." }]
      )
    end

    it "carries the destination in structured content" do
      expect(response.structured_content).to include(
        "format" => "html", "destination" => "tmp/report.html", "byte_size" => 2048
      )
    end
  end

  describe ".error" do
    it "returns an isError result with a stable code" do
      response = described_class.error(code: "invalid_path", message: "not a Ruby file: README.md")

      expect(response).to be_error
      expect(response.content).to eq([{ type: "text", text: "not a Ruby file: README.md" }])
      expect(response.structured_content).to eq(
        "error" => { "code" => "invalid_path", "message" => "not a Ruby file: README.md" }
      )
    end

    it "includes the parameter when known" do
      response = described_class.error(code: "invalid_request", message: "bad",
                                       parameter: "grouping")

      expect(response.structured_content["error"]["parameter"]).to eq("grouping")
    end
  end
end
