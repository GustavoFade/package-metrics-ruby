# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Analysis over project fixtures" do
  def analyze(fixture)
    PackageMetrics.analyze("lib", root: project_fixture(fixture))
  end

  def metrics(result, name)
    package = result.package(name)
    {
      type_count: package.type_count,
      abstract_type_count: package.abstract_type_count,
      afferent_coupling: package.afferent_coupling,
      efferent_coupling: package.efferent_coupling,
      abstractness: package.abstractness,
      instability: package.instability,
      distance: package.distance,
      zone: package.zone
    }
  end

  it "analyzes clean layers" do
    result = analyze("clean_layers")

    expect(metrics(result, "CleanLayers::Domain")).to eq(
      type_count: 2, abstract_type_count: 1, afferent_coupling: 2, efferent_coupling: 0,
      abstractness: 0.5, instability: 0.0, distance: 0.5, zone: :adequate
    )
    expect(metrics(result, "CleanLayers::Application")).to eq(
      type_count: 1, abstract_type_count: 0, afferent_coupling: 1, efferent_coupling: 1,
      abstractness: 0.0, instability: 0.5, distance: 0.5, zone: :adequate
    )
    expect(metrics(result, "CleanLayers::Infrastructure")).to include(
      afferent_coupling: 0, efferent_coupling: 1, instability: 1.0, distance: 0.0
    )
    expect(metrics(result, "CleanLayers::Presentation")).to include(
      afferent_coupling: 0, efferent_coupling: 1, instability: 1.0, distance: 0.0
    )
    expect(result.package("CleanLayers::Presentation").dependencies)
      .to eq(["CleanLayers::Application"])
    expect(result.overview.average_distance).to eq(0.25)
  end

  it "analyzes cyclic dependencies without looping" do
    result = analyze("cyclic_dependencies")

    expect(metrics(result, "Cycle::Alpha")).to eq(
      type_count: 1, abstract_type_count: 0, afferent_coupling: 1, efferent_coupling: 1,
      abstractness: 0.0, instability: 0.5, distance: 0.5, zone: :adequate
    )
    expect(metrics(result, "Cycle::Beta")).to include(
      afferent_coupling: 1, efferent_coupling: 1, distance: 0.5
    )
  end

  it "identifies the god package in the zone of pain" do
    result = analyze("god_package")

    expect(metrics(result, "GodPackage::Hub")).to eq(
      type_count: 1, abstract_type_count: 0, afferent_coupling: 3, efferent_coupling: 0,
      abstractness: 0.0, instability: 0.0, distance: 1.0, zone: :pain
    )
    expect(result.package("GodPackage::Hub").dependents).to eq(
      %w[GodPackage::FeatureA GodPackage::FeatureB GodPackage::FeatureC]
    )
    %w[FeatureA FeatureB FeatureC].each do |feature|
      expect(metrics(result, "GodPackage::#{feature}")).to include(
        afferent_coupling: 0, efferent_coupling: 1, instability: 1.0
      )
    end
  end

  it "applies the abstractness rule to modules, abstract classes, and service objects" do
    result = analyze("abstractness")
    package = result.package("Abstractness")

    expect(package.type_count).to eq(4)
    expect(package.abstract_type_count).to eq(2)
    expect(package.abstractness).to eq(0.5)
    expect(package.afferent_coupling).to eq(0)
    expect(package.efferent_coupling).to eq(0)
  end

  it "aggregates a namespace spread across files" do
    result = analyze("multi_file_namespace")

    expect(metrics(result, "Multi::Shared")).to eq(
      type_count: 2, abstract_type_count: 0, afferent_coupling: 1, efferent_coupling: 0,
      abstractness: 0.0, instability: 0.0, distance: 1.0, zone: :pain
    )
    expect(metrics(result, "Multi::Consumer")).to include(
      afferent_coupling: 0, efferent_coupling: 1, instability: 1.0, distance: 0.0
    )
  end

  it "ignores external constants" do
    result = analyze("external_constants")

    expect(metrics(result, "External::Feature")).to eq(
      type_count: 1, abstract_type_count: 0, afferent_coupling: 0, efferent_coupling: 0,
      abstractness: 0.0, instability: 0.0, distance: 1.0, zone: :pain
    )
  end

  it "resolves require, require_relative, and require_all edges" do
    result = analyze("load_directives")

    expect(metrics(result, "Loads::BasePackage")).to include(
      afferent_coupling: 3, efferent_coupling: 0
    )
    expect(metrics(result, "Loads::RelativeUserPackage")).to include(
      afferent_coupling: 1, efferent_coupling: 1, instability: 0.5
    )
    expect(metrics(result, "Loads::RequireUserPackage")).to include(
      afferent_coupling: 1, efferent_coupling: 1, instability: 0.5
    )
    expect(metrics(result, "Loads::AllUserPackage")).to include(
      afferent_coupling: 0, efferent_coupling: 3, instability: 1.0
    )
    expect(metrics(result, "Loads::ExternalUserPackage")).to include(
      afferent_coupling: 0, efferent_coupling: 0
    )
    expect(metrics(result, "Loads::DynamicUserPackage")).to include(
      afferent_coupling: 0, efferent_coupling: 0
    )
    expect(metrics(result, "Loads::AmbiguousUserPackage")).to include(
      afferent_coupling: 0, efferent_coupling: 0
    )
  end

  it "continues after invalid files and lists them as skipped" do
    result = analyze("invalid_files")

    expect(result.skipped_files.map(&:path)).to eq(
      ["lib/invalid/binary.rb", "lib/invalid/syntax_error.rb"]
    )
    expect(result.skipped_files.map(&:reason)).to contain_exactly(:encoding_error, :syntax_error)
    expect(metrics(result, "Invalid::Good")).to include(
      type_count: 1, afferent_coupling: 0, efferent_coupling: 0
    )
  end
end
