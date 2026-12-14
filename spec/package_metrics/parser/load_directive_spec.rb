# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Parser::LoadDirective do
  subject(:directive) do
    described_class.new(
      kind: :require_relative,
      raw_path: "core",
      resolution: :exact,
      resolved_paths: ["lib/billing/core.rb"],
      file_path: "lib/billing/ledger.rb",
      line: 1
    )
  end

  it "exposes the directive data" do
    expect(directive).to have_attributes(
      kind: :require_relative,
      raw_path: "core",
      resolution: :exact,
      resolved_paths: ["lib/billing/core.rb"],
      file_path: "lib/billing/ledger.rb",
      line: 1
    )
  end

  it "is frozen, including the resolved paths" do
    expect(directive).to be_frozen
    expect(directive.resolved_paths).to be_frozen
  end

  describe "defaults" do
    it "starts unresolved with no paths" do
      unresolved = described_class.new(
        kind: :require,
        raw_path: "json",
        file_path: "lib/a.rb",
        line: 2
      )

      expect(unresolved.resolution).to eq(:unresolved)
      expect(unresolved.resolved_paths).to eq([])
    end
  end

  describe "value validation" do
    it "rejects unknown kinds" do
      expect do
        described_class.new(kind: :include, raw_path: "x", file_path: "a.rb", line: 1)
      end.to raise_error(ArgumentError)
    end

    it "rejects unknown resolutions" do
      expect do
        described_class.new(
          kind: :require, raw_path: "x", resolution: :maybe, file_path: "a.rb", line: 1
        )
      end.to raise_error(ArgumentError)
    end
  end
end
