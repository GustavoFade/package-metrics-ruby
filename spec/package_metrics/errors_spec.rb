# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Error do
  it "inherits from StandardError" do
    expect(described_class).to be < StandardError
  end

  it "is the base of ConfigurationError" do
    expect(PackageMetrics::ConfigurationError).to be < described_class
  end

  it "is the base of PathError" do
    expect(PackageMetrics::PathError).to be < described_class
  end

  it "is the base of AnalysisError" do
    expect(PackageMetrics::AnalysisError).to be < described_class
  end

  it "preserves the provided message" do
    error = PackageMetrics::PathError.new("path not found: lib")

    expect(error.message).to eq("path not found: lib")
  end
end
