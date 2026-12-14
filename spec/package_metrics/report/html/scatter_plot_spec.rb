# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Report::Html::ScatterPlot do
  subject(:svg) { described_class.call(views).to_s }

  let(:views) do
    [
      view_for(build(:package, name: "Adequate", type_count: 2, abstract_type_count: 1,
                               afferent_coupling: 1, efferent_coupling: 1), 0),
      view_for(build(:package, name: "Pain", type_count: 2, abstract_type_count: 0,
                               afferent_coupling: 0, efferent_coupling: 0), 1),
      view_for(build(:package, name: "Useless", type_count: 1, abstract_type_count: 1,
                               afferent_coupling: 0, efferent_coupling: 1), 2)
    ]
  end

  def view_for(package, index)
    PackageMetrics::Report::Html::PackageView.new(package, index: index)
  end

  it "renders an accessible SVG with a labelled description" do
    expect(svg).to include('id="scatter-plot"')
    expect(svg).to include('role="img"')
    expect(svg).to include('aria-labelledby="scatter-title"')
    expect(svg).to include('aria-describedby="scatter-desc"')
    expect(svg).to include('viewBox="0 0 640 640"')
    expect(svg).to include('<title id="scatter-title">')
    expect(svg).to include('<desc id="scatter-desc">')
  end

  it "labels the axes and ticks" do
    expect(svg).to include("I (Instability)")
    expect(svg).to include("A (Abstractness)")
    expect(svg.scan(">0.0<").length).to eq(2)
    expect(svg.scan(">0.5<").length).to eq(2)
    expect(svg.scan(">1.0<").length).to eq(2)
  end

  it "draws the main sequence and the zone boundaries" do
    expect(svg).to include(
      'class="main-sequence" x1="80.00" y1="40.00" x2="600.00" y2="560.00"'
    )
    expect(svg).to include(
      'class="zone-boundary" x1="80.00" y1="404.00" x2="236.00" y2="560.00"'
    )
    expect(svg).to include(
      'class="zone-boundary" x1="444.00" y1="40.00" x2="600.00" y2="196.00"'
    )
    expect(svg).to include("stroke-dasharray")
  end

  it "shades the corner zones" do
    expect(svg).to include('class="plot-zone plot-zone-pain"')
    expect(svg).to include('points="80.00,560.00 236.00,560.00 80.00,404.00"')
    expect(svg).to include('class="plot-zone plot-zone-uselessness"')
    expect(svg).to include('points="600.00,40.00 444.00,40.00 600.00,196.00"')
  end

  describe "markers" do
    it "plots the adequate package as a linked circle" do
      expect(svg).to include(
        '<a class="chart-point zone-adequate" href="#pkg-0001" data-package="pkg-0001">'
      )
      expect(svg).to include('<circle cx="340.00" cy="300.00" r="5" />')
    end

    it "plots the pain package as a triangle" do
      expect(svg).to include('href="#pkg-0002"')
      expect(svg).to include(
        '<polygon points="80.00,554.00 74.00,566.00 86.00,566.00" />'
      )
    end

    it "plots the uselessness package as a square" do
      expect(svg).to include('href="#pkg-0003"')
      expect(svg).to include('<rect x="595.00" y="35.00" width="10" height="10" />')
    end
  end

  it "escapes marker titles" do
    view = view_for(build(:package, name: "<Evil> & Co", type_count: 1,
                                    abstract_type_count: 0, afferent_coupling: 1,
                                    efferent_coupling: 1), 0)

    expect(described_class.call([view]).to_s).to include("&lt;Evil&gt; &amp; Co")
  end

  it "is deterministic" do
    first = described_class.call(views).to_s
    second = described_class.call(views).to_s

    expect(first).to eq(second)
  end
end
