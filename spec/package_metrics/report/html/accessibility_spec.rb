# frozen_string_literal: true

require "spec_helper"

RSpec.describe "HTML report accessibility" do
  subject(:html) { PackageMetrics::Report::HtmlExporter.call(result) }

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

  it "declares the language and provides landmarks" do
    expect(html).to include('<html lang="en">')
    expect(html).to include('<header class="report-header">')
    expect(html).to include('<main id="main">')
    expect(html).to include('class="skip-link" href="#main"')
  end

  it "labels every section with its heading" do
    %w[overview analysis-metadata ranking main-sequence packages package-details
       skipped-files].each do |section|
      expect(html).to match(/<section id="#{section}" aria-labelledby="[^"]+"/)
    end
  end

  it "gives the metrics table a caption and scoped headers" do
    expect(html).to include("<caption>Metrics for every analyzed package</caption>")
    expect(html).to include('scope="col"')
  end

  it "exposes the default sort state on the package column" do
    expect(html).to include('aria-sort="ascending"')
    expect(html).to include('data-sort="name"')
  end

  it "enumerates every sortable column" do
    %w[name types abstract-types ca ce a i d zone].each do |key|
      expect(html).to include(%(data-sort="#{key}"))
    end
  end

  it "labels the filter controls" do
    expect(html).to include('<label for="package-filter">')
    expect(html).to include('<input id="package-filter"')
    expect(html).to include('<label for="zone-filter">')
    expect(html).to include('<select id="zone-filter">')
    expect(html).to include('id="visible-count"')
  end

  it "conveys statuses with text and symbols, not color alone" do
    expect(html).to include("Not configured")
    expect(html).to include("Exceeded")
    expect(html).to include("✗")
  end

  it "makes the details region live and focusable" do
    expect(html).to include('aria-live="polite"')
    expect(html).to include('<h2 id="details-heading" tabindex="-1">')
  end

  it "exposes the theme toggle state" do
    expect(html).to include('id="theme-toggle"')
    expect(html).to include('aria-pressed="false"')
  end

  it "describes the diagram for assistive technology" do
    expect(html).to include('<title id="scatter-title">')
    expect(html).to include('<desc id="scatter-desc">')
  end

  it "sorts a newly chosen column ascending on the first click" do
    script = File.read(
      File.join(PackageMetrics::Report::HtmlExporter::TEMPLATE_DIRECTORY, "report.js")
    )

    expect(script).to include("direction = 1")
    expect(script).to include("ascending")
    expect(script).to include("aria-sort")
  end

  it "moves focus to the details heading on selection" do
    script = File.read(
      File.join(PackageMetrics::Report::HtmlExporter::TEMPLATE_DIRECTORY, "report.js")
    )

    expect(script).to include(".focus()")
  end
end
