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

    it "maps an invalid argument to invalid_request with the parameter" do
      response = service.analyze(paths: ["lib"], grouping: "module")

      expect(response).to be_error
      expect(response.structured_content.dig("error", "code")).to eq("invalid_request")
      expect(response.structured_content.dig("error", "parameter")).to eq("grouping")
      expect(response.structured_content.dig("error", "message"))
        .to eq("grouping must be one of namespace, file, class")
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
end
