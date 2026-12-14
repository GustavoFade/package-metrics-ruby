# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Report::Overview do
  def skipped(path)
    PackageMetrics::Report::SkippedFile.new(path: path, reason: :syntax_error, message: "bad")
  end

  it "summarizes packages, average distance, and skipped files" do
    packages = [
      build(:package, name: "Stable", type_count: 2, abstract_type_count: 1,
                      afferent_coupling: 0, efferent_coupling: 0),
      build(:package, name: "Coupled", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 1, efferent_coupling: 1)
    ]

    overview = described_class.new(
      packages: packages, skipped_files: [skipped("lib/broken.rb")], distance_threshold: 0.4
    )

    expect(overview.package_count).to eq(2)
    expect(overview.average_distance).to eq(0.5)
    expect(overview.packages_above_distance).to eq(2)
    expect(overview.skipped_file_count).to eq(1)
  end

  it "counts packages above the distance threshold only when configured" do
    packages = [build(:package, type_count: 1, abstract_type_count: 0,
                                afferent_coupling: 3, efferent_coupling: 0)]

    expect(
      described_class.new(packages: packages, skipped_files: []).packages_above_distance
    ).to eq(0)
    expect(
      described_class.new(packages: packages, skipped_files: [],
                          distance_threshold: 0.5).packages_above_distance
    ).to eq(1)
  end

  it "handles an empty result" do
    overview = described_class.new(packages: [], skipped_files: [])

    expect(overview.package_count).to eq(0)
    expect(overview.average_distance).to eq(0.0)
    expect(overview.zone_counts).to eq(pain: 0, uselessness: 0, adequate: 0)
  end

  it "counts the packages per zone" do
    packages = [
      build(:package, name: "Pain", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 3, efferent_coupling: 0),
      build(:package, name: "Useless", type_count: 1, abstract_type_count: 1,
                      afferent_coupling: 0, efferent_coupling: 1),
      build(:package, name: "Adequate", type_count: 2, abstract_type_count: 1,
                      afferent_coupling: 1, efferent_coupling: 1)
    ]

    overview = described_class.new(packages: packages, skipped_files: [])

    expect(overview.zone_counts).to eq(pain: 1, uselessness: 1, adequate: 1)
  end
end
