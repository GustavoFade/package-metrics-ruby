# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

RSpec.describe "Configuration integration" do
  let(:root) { project_fixture("clean_layers") }
  let(:dir) { Dir.mktmpdir }

  after { FileUtils.remove_entry(dir) }

  def write_config(content)
    path = File.join(dir, ".package_metrics.yml")
    File.write(path, content)
    path
  end

  def analyze_with(config)
    PackageMetrics.analyze(config.paths, root: root, config: config)
  end

  it "applies paths, grouping, exclusions, and thresholds from a file" do
    path = write_config(<<~YAML)
      paths: [lib]
      exclude: ["**/application.rb"]
      grouping: file
      thresholds:
        distance: 0.4
        afferent: 10
    YAML

    config = PackageMetrics::Configuration.load_file(path)
    result = analyze_with(config)

    expect(result.metadata.paths).to eq(["lib"])
    expect(result.metadata.grouping).to eq(:file)
    expect(result.metadata.excludes).to eq(["**/application.rb"])
    expect(result.metadata.thresholds).to eq(distance: 0.4, afferent: 10, efferent: nil)
    expect(result.overview.packages_above_distance).to eq(2)
  end

  it "never exposes excluded files or packages" do
    config = PackageMetrics::Configuration.from_hash(exclude: ["**/presentation.rb"])
    result = PackageMetrics.analyze(["lib"], root: root, config: config)

    names = result.packages.map(&:name)

    expect(names).not_to include("CleanLayers::Presentation")
    expect(result.package("CleanLayers::Application").afferent_coupling).to eq(0)
  end

  it "groups packages by relative file path when configured" do
    config = PackageMetrics::Configuration.from_hash(grouping: :file)
    result = PackageMetrics.analyze(["lib"], root: root, config: config)

    expect(result.packages.map(&:name)).to eq(
      %w[
        lib/clean_layers/application.rb
        lib/clean_layers/domain.rb
        lib/clean_layers/infrastructure.rb
        lib/clean_layers/presentation.rb
      ]
    )
  end

  it "returns an empty result when exclusions remove the entire scope" do
    config = PackageMetrics::Configuration.from_hash(exclude: ["**/*.rb"])
    result = PackageMetrics.analyze(["lib"], root: root, config: config)

    expect(result.packages).to be_empty
    expect(result.overview.package_count).to eq(0)
  end
end
