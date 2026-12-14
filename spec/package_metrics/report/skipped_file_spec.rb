# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Report::SkippedFile do
  subject(:skipped) do
    described_class.new(path: "lib/broken.rb", reason: :syntax_error, message: "unexpected token")
  end

  it "exposes the skipped file data" do
    expect(skipped).to have_attributes(
      path: "lib/broken.rb",
      reason: :syntax_error,
      message: "unexpected token"
    )
  end

  it "is frozen" do
    expect(skipped).to be_frozen
  end
end
