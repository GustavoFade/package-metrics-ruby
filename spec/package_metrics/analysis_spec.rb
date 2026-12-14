# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Analysis do
  let(:clean_layers_root) { project_fixture("clean_layers") }

  def analyze(root, paths: ["lib"], **options)
    described_class.new(root: root, paths: paths, **options).call
  end

  it "builds packages with hand-calculated metrics from constant references and loads" do
    result = analyze(clean_layers_root)

    expect(result.packages.map(&:name)).to eq(
      %w[CleanLayers::Application CleanLayers::Domain
         CleanLayers::Infrastructure CleanLayers::Presentation]
    )
    expect(result.package("CleanLayers::Domain")).to have_attributes(
      type_count: 2,
      abstract_type_count: 1,
      afferent_coupling: 2,
      efferent_coupling: 0,
      abstractness: 0.5,
      instability: 0.0,
      distance: 0.5
    )
    expect(result.package("CleanLayers::Application").efferent_coupling).to eq(1)
    expect(result.package("CleanLayers::Application").dependencies)
      .to eq(["CleanLayers::Domain"])
  end

  it "reads and parses each file exactly once" do
    allow(File).to receive(:read).and_call_original
    allow(Prism).to receive(:parse).and_call_original

    analyze(clean_layers_root)

    expect(File).to have_received(:read).exactly(4).times
    expect(Prism).to have_received(:parse).exactly(4).times
  end

  it "records skipped files without interrupting the analysis" do
    result = analyze(project_fixture("invalid_files"))

    expect(result.skipped_files.map(&:path)).to eq(
      ["lib/invalid/binary.rb", "lib/invalid/syntax_error.rb"]
    )
    expect(result.skipped_files.map(&:reason)).to contain_exactly(:encoding_error, :syntax_error)
    expect(result.packages.map(&:name)).to eq(["Invalid::Good"])
  end

  it "returns an empty result for a scope without Ruby files" do
    result = analyze(project_fixture("empty_scope"), paths: ["."])

    expect(result.packages).to be_empty
    expect(result.overview.package_count).to eq(0)
    expect(result.overview.average_distance).to eq(0.0)
  end

  it "produces deterministic ordering across runs" do
    first = analyze(project_fixture("load_directives"))
    second = analyze(project_fixture("load_directives"))

    expect(first.packages.map(&:name)).to eq(second.packages.map(&:name))
    expect(first.ranking).to eq(second.ranking)
    expect(first.packages.map(&:dependencies)).to eq(second.packages.map(&:dependencies))
  end

  it "declares the effective metadata" do
    result = analyze(clean_layers_root, excludes: ["**/spec/**"], grouping: :namespace)

    expect(result.metadata.paths).to eq(["lib"])
    expect(result.metadata.grouping).to eq(:namespace)
    expect(result.metadata.excludes).to eq(["**/spec/**"])
  end

  it "raises PathError for a nonexistent path" do
    expect { analyze(clean_layers_root, paths: ["missing"]) }
      .to raise_error(PackageMetrics::PathError, /path not found: missing/)
  end

  it "supports class grouping" do
    result = analyze(clean_layers_root, grouping: :class)

    expect(result.metadata.grouping).to eq(:class)
    expect(result.packages.map(&:name)).to include("CleanLayers::Domain::Order")
  end

  it "rejects an unsupported grouping" do
    expect { analyze(clean_layers_root, grouping: :galaxy) }
      .to raise_error(PackageMetrics::ConfigurationError, /grouping/)
  end

  it "accepts string keys in a programmatic config hash" do
    result = described_class.new(
      root: clean_layers_root, paths: ["lib"],
      config: { "grouping" => "file", "thresholds" => { "distance" => 0.4 } }
    ).call

    expect(result.metadata.grouping).to eq(:file)
    expect(result.metadata.thresholds[:distance]).to eq(0.4)
  end
end
