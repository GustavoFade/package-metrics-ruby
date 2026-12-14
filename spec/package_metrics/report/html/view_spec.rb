# frozen_string_literal: true

require "spec_helper"
require "json"

RSpec.describe PackageMetrics::Report::Html::View do
  subject(:view) { described_class.new(result, title: title) }

  let(:title) { nil }
  let(:metadata) do
    PackageMetrics::Report::Metadata.new(
      paths: ["lib"], grouping: :namespace, excludes: ["**/spec/**"],
      thresholds: { distance: 0.3, afferent: nil, efferent: nil }
    )
  end
  let(:packages) do
    [
      build(:package, name: "Billing", type_count: 2, abstract_type_count: 0,
                      afferent_coupling: 1, efferent_coupling: 1,
                      dependencies: ["Core"], dependents: ["Web"]),
      build(:package, name: "Core", type_count: 4, abstract_type_count: 2,
                      afferent_coupling: 2, efferent_coupling: 0,
                      dependencies: [], dependents: ["Billing"])
    ]
  end
  let(:skipped_files) do
    [
      PackageMetrics::Report::SkippedFile.new(
        path: "lib/z.rb", reason: :syntax_error, message: "unexpected token"
      ),
      PackageMetrics::Report::SkippedFile.new(
        path: "lib/a.rb", reason: :unreadable, message: "permission denied"
      )
    ]
  end
  let(:result) do
    PackageMetrics::Report::AnalysisResult.new(
      metadata: metadata, packages: packages, skipped_files: skipped_files
    )
  end

  describe "#title" do
    it "derives the default title from the analyzed paths" do
      expect(view.title).to eq("PackageMetrics — Architecture report: lib")
    end

    context "with a configured title" do
      let(:title) { "Billing architecture" }

      it "uses it verbatim" do
        expect(view.title).to eq("Billing architecture")
      end
    end

    context "with a blank title" do
      let(:title) { "" }

      it "falls back to the default" do
        expect(view.title).to eq("PackageMetrics — Architecture report: lib")
      end
    end
  end

  describe "#metadata_rows" do
    it "declares every effective analysis setting" do
      expect(view.metadata_rows).to eq(
        [
          ["Analyzed paths", "lib"],
          ["Grouping", "namespace"],
          ["Excluded paths", "**/spec/**"],
          ["Distance threshold", "0.3"],
          ["Afferent threshold (Ca)", "not configured"],
          ["Efferent threshold (Ce)", "not configured"],
          ["Distance gate", "not set"],
          ["Tool version", PackageMetrics::VERSION],
          ["Data schema", "1.0"]
        ]
      )
    end
  end

  describe "#overview" do
    it "formats the overview values" do
      expect(view.overview).to eq(
        package_count: 2,
        average_distance: "0.5000",
        packages_above_distance: 2,
        skipped_file_count: 2,
        zone_counts: { pain: 0, uselessness: 0, adequate: 2 }
      )
    end
  end

  describe "legends" do
    it "lists the zones with labels, symbols, and counts" do
      expect(view.zone_legend).to eq(
        [
          { key: :pain, label: "Pain", symbol: "▲", count: 0 },
          { key: :uselessness, label: "Uselessness", symbol: "■", count: 0 },
          { key: :adequate, label: "Adequate", symbol: "●", count: 2 }
        ]
      )
    end

    it "lists the threshold statuses with labels and symbols" do
      expect(view.status_legend).to eq(
        [
          { key: :ok, label: "OK", symbol: "✓" },
          { key: :exceeded, label: "Exceeded", symbol: "✗" },
          { key: :not_configured, label: "Not configured", symbol: "–" }
        ]
      )
    end
  end

  describe "#packages" do
    it "orders the views like the result and numbers the ids" do
      expect(view.packages.map(&:name)).to eq(%w[Billing Core])
      expect(view.packages.map(&:id)).to eq(%w[pkg-0001 pkg-0002])
    end

    it "attaches each package's threshold statuses" do
      billing = view.packages.first

      expect(billing.status_label(:distance)).to eq("Exceeded")
      expect(billing.status_label(:efferent)).to eq("Not configured")
    end

    it "resolves related package links by id" do
      billing = view.packages.first

      expect(billing.dependencies).to eq([{ name: "Core", id: "pkg-0002" }])
      expect(billing.dependents).to eq([{ name: "Web", id: nil }])
    end
  end

  describe "chart points" do
    it "maps each package to its diagram coordinates and shape" do
      billing = view.packages.first
      core = view.packages.last

      expect([billing.point.x, billing.point.y]).to eq([340.0, 560.0])
      expect(billing.point.shape).to eq("circle")
      expect([core.point.x, core.point.y]).to eq([80.0, 300.0])
    end
  end

  describe "#scatter_plot" do
    it "renders an accessible SVG with one marker per package" do
      svg = view.scatter_plot.to_s

      expect(svg).to include('<svg id="scatter-plot"')
      expect(svg.scan('class="chart-point').length).to eq(2)
    end
  end

  describe "#ranking" do
    it "resolves the result ranking to package views" do
      expect(view.ranking.map(&:name)).to eq(%w[Billing Core])
    end

    context "with more than ten packages" do
      let(:packages) do
        (1..12).map do |number|
          build(:package, name: format("Package%02d", number), type_count: 2,
                          abstract_type_count: 0, afferent_coupling: 1, efferent_coupling: 1)
        end
      end

      it "limits the priority list to the first ten" do
        expect(view.ranking.length).to eq(10)
      end
    end
  end

  describe "#skipped_files" do
    it "keeps the stable path order with reasons and messages" do
      expect(view.skipped_files.map(&:path)).to eq(%w[lib/a.rb lib/z.rb])
      expect(view.skipped_files.map(&:reason)).to eq(%i[unreadable syntax_error])
      expect(view.skipped_files.map(&:message))
        .to eq(["permission denied", "unexpected token"])
    end
  end

  describe "#embedded_json" do
    it "embeds the same payload as the JSON export" do
      embedded = JSON.parse(view.embedded_json)
      exported = JSON.parse(PackageMetrics::Report::JsonExporter.call(result))

      expect(embedded).to eq(exported)
    end
  end

  describe "empty analysis" do
    let(:packages) { [] }
    let(:skipped_files) { [] }

    it "has no packages or ranking but keeps a valid title" do
      expect(view.packages).to be_empty
      expect(view.ranking).to be_empty
      expect(view.any_packages?).to be(false)
      expect(view.overview[:package_count]).to eq(0)
      expect(view.title).to include("PackageMetrics")
    end
  end
end
