# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Report::Html::PackageView do
  subject(:view) do
    described_class.new(package, index: index, statuses: statuses, name_to_id: name_to_id)
  end

  let(:index) { 0 }
  let(:name_to_id) { { "Core" => "pkg-0002" } }
  let(:package) do
    build(
      :package,
      name: "Billing",
      type_count: 2,
      abstract_type_count: 0,
      afferent_coupling: 1,
      efferent_coupling: 1,
      dependencies: ["Core"],
      dependents: ["Web"]
    )
  end
  let(:statuses) do
    {
      distance: status(:distance, limit: 0.3, value: package.distance),
      afferent: status(:afferent, limit: 5, value: package.afferent_coupling),
      efferent: status(:efferent, limit: nil, value: package.efferent_coupling)
    }
  end

  def status(metric, limit:, value:)
    PackageMetrics::Report::ThresholdStatus.new(
      package_name: "Billing", metric: metric, limit: limit, value: value
    )
  end

  it "builds a deterministic one-based id" do
    expect(view.id).to eq("pkg-0001")
    expect(described_class.new(package, index: 41).id).to eq("pkg-0042")
  end

  it "exposes the raw package values" do
    expect(view.name).to eq("Billing")
    expect(view.type_count).to eq(2)
    expect(view.abstract_type_count).to eq(0)
    expect(view.afferent_coupling).to eq(1)
    expect(view.efferent_coupling).to eq(1)
  end

  it "formats metrics with two decimals in cells and four in details" do
    expect(view.abstractness_text).to eq("0.00")
    expect(view.instability_text).to eq("0.50")
    expect(view.distance_text).to eq("0.50")
    expect(view.abstractness_full).to eq("0.0000")
    expect(view.instability_full).to eq("0.5000")
    expect(view.distance_full).to eq("0.5000")
  end

  it "formats non-round values without locale side effects" do
    thirds = build(:package, name: "Thirds", type_count: 3, abstract_type_count: 2,
                             afferent_coupling: 1, efferent_coupling: 1)
    view = described_class.new(thirds, index: 0)

    expect(view.abstractness_text).to eq("0.67")
    expect(view.abstractness_full).to eq("0.6667")
  end

  describe "zones" do
    it "labels an adequate zone with its symbol" do
      expect(view.zone).to eq(:adequate)
      expect(view.zone_label).to eq("Adequate")
      expect(view.zone_symbol).to eq("●")
    end

    it "labels the zone of pain with a triangle" do
      pain = build(:package, name: "Pain", type_count: 2, abstract_type_count: 0,
                             afferent_coupling: 0, efferent_coupling: 0)

      expect(pain_view(pain).zone_label).to eq("Pain")
      expect(pain_view(pain).zone_symbol).to eq("▲")
    end

    it "labels the zone of uselessness with a square" do
      useless = build(:package, name: "Useless", type_count: 1, abstract_type_count: 1,
                                afferent_coupling: 0, efferent_coupling: 1)

      expect(pain_view(useless).zone_label).to eq("Uselessness")
      expect(pain_view(useless).zone_symbol).to eq("■")
    end
  end

  def pain_view(package)
    described_class.new(package, index: 0)
  end

  describe "threshold statuses" do
    it "reports whether the distance threshold is exceeded" do
      expect(view.distance_exceeded?).to be(true)
    end

    it "labels and symbolizes each status" do
      expect(view.status_label(:distance)).to eq("Exceeded")
      expect(view.status_symbol(:distance)).to eq("✗")
      expect(view.status_label(:afferent)).to eq("OK")
      expect(view.status_symbol(:afferent)).to eq("✓")
      expect(view.status_label(:efferent)).to eq("Not configured")
      expect(view.status_symbol(:efferent)).to eq("–")
    end

    it "defaults to not configured without a status" do
      unconfigured = described_class.new(package, index: 0)

      expect(unconfigured.status_label(:distance)).to eq("Not configured")
      expect(unconfigured.distance_exceeded?).to be(false)
    end

    it "maps each status to a stable key" do
      expect(view.status_key(:distance)).to eq(:exceeded)
      expect(view.status_key(:afferent)).to eq(:ok)
      expect(view.status_key(:efferent)).to eq(:not_configured)
    end
  end

  describe "related packages" do
    it "links dependencies and dependents by target id" do
      expect(view.dependencies).to eq([{ name: "Core", id: "pkg-0002" }])
      expect(view.dependents).to eq([{ name: "Web", id: nil }])
    end
  end
end
