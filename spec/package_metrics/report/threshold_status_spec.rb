# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Report::ThresholdStatus do
  def status(metric:, limit:, value:, package_name: "Billing")
    described_class.new(package_name: package_name, metric: metric, limit: limit, value: value)
  end

  it "is ok when the value does not exceed the limit" do
    expect(status(metric: :distance, limit: 0.5, value: 0.4).status).to eq(:ok)
    expect(status(metric: :distance, limit: 0.5, value: 0.5).status).to eq(:ok)
  end

  it "is exceeded when the value is strictly above the limit" do
    expect(status(metric: :distance, limit: 0.5, value: 0.5001).status).to eq(:exceeded)
    expect(status(metric: :afferent, limit: 3, value: 4).status).to eq(:exceeded)
    expect(status(metric: :efferent, limit: 3, value: 4).status).to eq(:exceeded)
  end

  it "is not_configured when there is no limit" do
    expect(status(metric: :distance, limit: nil, value: 0.9).status).to eq(:not_configured)
    expect(status(metric: :afferent, limit: nil, value: 10).status).to eq(:not_configured)
    expect(status(metric: :efferent, limit: nil, value: 10).status).to eq(:not_configured)
  end

  it "exposes the evaluated fields and is frozen" do
    evaluated = status(metric: :efferent, limit: 2, value: 3)

    expect(evaluated).to have_attributes(
      package_name: "Billing", metric: :efferent, limit: 2, value: 3, status: :exceeded
    )
    expect(evaluated).to be_frozen
  end

  it "builds one status per metric for a package" do
    package = build(:package, name: "Billing", type_count: 2, abstract_type_count: 1,
                              afferent_coupling: 2, efferent_coupling: 1)
    thresholds = { distance: 0.1, afferent: 1, efferent: nil }

    statuses = described_class.for_package(package, thresholds)

    expect(statuses.map(&:metric)).to eq(%i[distance afferent efferent])
    expect(statuses.map(&:status)).to eq(%i[exceeded exceeded not_configured])
    expect(statuses.first.value).to eq(0.1667)
    expect(statuses[1].value).to eq(2)
  end
end
