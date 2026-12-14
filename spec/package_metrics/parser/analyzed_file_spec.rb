# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Parser::AnalyzedFile do
  subject(:analyzed_file) do
    described_class.new(
      relative_path: "lib/billing.rb",
      types: [build(:type_definition)],
      methods: [],
      references: [build(:reference)],
      load_directives: []
    )
  end

  it "exposes the compact record" do
    expect(analyzed_file).to have_attributes(
      relative_path: "lib/billing.rb",
      skip_reason: nil,
      error_message: nil
    )
    expect(analyzed_file.types.length).to eq(1)
    expect(analyzed_file.references.length).to eq(1)
  end

  it "is frozen" do
    expect(analyzed_file).to be_frozen
    expect(analyzed_file.types).to be_frozen
  end

  it "is not skipped by default" do
    expect(analyzed_file).not_to be_skipped
  end

  it "reports skipped files with a reason" do
    skipped = described_class.new(
      relative_path: "lib/broken.rb",
      skip_reason: :syntax_error,
      error_message: "unexpected token"
    )

    expect(skipped).to be_skipped
    expect(skipped.skip_reason).to eq(:syntax_error)
  end
end
