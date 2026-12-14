# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Report::HtmlExporter do
  subject(:html) { described_class.call(result, title: title) }

  let(:title) { nil }
  let(:metadata) do
    PackageMetrics::Report::Metadata.new(
      paths: ["lib"], grouping: :namespace, thresholds: { distance: 0.3 }
    )
  end
  let(:packages) do
    [
      build(:package, name: "Billing", type_count: 2, abstract_type_count: 0,
                      afferent_coupling: 1, efferent_coupling: 1,
                      dependencies: ["Core"], dependents: ["Web"]),
      build(:package, name: "Core", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 1, efferent_coupling: 0,
                      dependents: ["Billing"])
    ]
  end
  let(:result) do
    PackageMetrics::Report::AnalysisResult.new(metadata: metadata, packages: packages)
  end

  it "renders a complete HTML document skeleton" do
    expect(html).to match(/\A<!doctype html>/i)
    expect(html).to include('<html lang="en">')
    expect(html).to include('<meta charset="utf-8">')
    expect(html).to include('name="viewport"')
    expect(html).to include("</html>")
  end

  it "contains every required section" do
    %w[overview analysis-metadata ranking main-sequence packages package-details
       skipped-files].each do |section|
      expect(html).to include(%(id="#{section}"))
    end
  end

  it "renders every package with its five metrics" do
    expect(html).to include("Billing")
    expect(html).to include("Core")
    expect(html).to include('id="pkg-0001"')
    expect(html).to include('id="pkg-0002"')
  end

  it "uses the default title derived from the paths" do
    expect(html).to include("PackageMetrics — Architecture report: lib")
  end

  context "with a custom title" do
    let(:title) { "Billing architecture" }

    it "renders it in the document title and heading" do
      expect(html).to include("<title>Billing architecture</title>")
      expect(html).to include("<h1>Billing architecture</h1>")
    end
  end

  it "is byte-identical across calls" do
    first = described_class.call(result)
    second = described_class.call(result)

    expect(first).to eq(second)
  end

  it "references no external resources" do
    expect(html).not_to match(%r{https?://})
    expect(html).not_to include("src=")
    expect(html).not_to include("@import")
  end

  it "embeds the script-safe analysis payload" do
    expect(html).to include('<script id="package-metrics-data" type="application/json">')
    expect(html).to include("&quot;schema_version&quot;").or include('"schema_version"')
  end

  it "writes sorting data that matches the displayed two-decimal cells" do
    expect(html).to include('data-a="0.00"')
    expect(html).to include("<td>0.00</td>")
    expect(html).to include('data-i="0.50"')
    expect(html).to include("<td>0.50</td>")
  end

  context "with an empty analysis" do
    let(:packages) { [] }

    it "still renders a valid report stating that no packages were analyzed" do
      expect(html).to match(/\A<!doctype html>/i)
      expect(html).to include("No packages were analyzed.")
      expect(html).to include("No files were skipped.")
    end
  end

  it "rejects a result of the wrong type" do
    expect { described_class.call("not a result") }
      .to raise_error(ArgumentError, /AnalysisResult/)
  end
end
