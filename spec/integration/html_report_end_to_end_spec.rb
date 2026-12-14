# frozen_string_literal: true

require "spec_helper"
require "open3"
require "rbconfig"
require "json"

RSpec.describe "HTML report end to end" do
  let(:project) { project_fixture("clean_layers") }

  def run_cli(*arguments)
    binary = File.expand_path("../../bin/package-metrics", __dir__)
    Open3.capture3(RbConfig.ruby, binary, *arguments, chdir: project.to_s)
  end

  def run_in(path, *arguments)
    binary = File.expand_path("../../bin/package-metrics", __dir__)
    Open3.capture3(RbConfig.ruby, binary, *arguments, chdir: path.to_s)
  end

  def embedded_payload(html)
    json = html[%r{<script id="package-metrics-data" type="application/json">(.*?)</script>}m, 1]
    JSON.parse(json)
  end

  it "generates a complete, offline report on stdout" do
    stdout, stderr, status = run_cli("analyze", "lib", "--format", "html", "--output", "-")

    expect(status.exitstatus).to eq(0)
    expect(stderr).to be_empty
    expect(stdout).to match(/\A<!doctype html>/i)

    %w[overview analysis-metadata ranking main-sequence packages package-details
       skipped-files].each do |section|
      expect(stdout).to include(%(id="#{section}"))
    end
    expect(stdout).not_to match(%r{https?://})
    expect(stdout).not_to include("src=")
    expect(stdout).not_to include("@import")
  end

  it "shows the same values as the JSON export" do
    html, = run_cli("analyze", "lib", "--format", "html", "--output", "-")
    json, = run_cli("analyze", "lib", "--format", "json", "--output", "-")
    payload = JSON.parse(json)

    payload["packages"].each do |package|
      expect(html).to include(package["name"])
      expect(html).to include(package["zone"])
    end
    expect(embedded_payload(html)).to eq(payload)
  end

  it "renders the diagram, the ranking, and the complete table without scripts" do
    html, = run_cli("analyze", "lib", "--format", "html", "--output", "-")
    packages = embedded_payload(html)["packages"]

    expect(html).to include('id="scatter-plot"')
    expect(html.scan('class="chart-point').length).to eq(packages.length)
    expect(html).to include('<ol class="ranking">')
    expect(html.scan('class="package-row').length).to eq(packages.length)
    expect(html.scan(/id="pkg-\d{4}"/).length).to eq(packages.length)
  end

  it "lists skipped files with their reasons and messages" do
    stdout, stderr, status = run_in(
      project_fixture("invalid_files"), "analyze", "lib", "--format", "html", "--output", "-"
    )

    expect(status.exitstatus).to eq(0)
    expect(stderr).to include("lib/invalid/syntax_error.rb")
    expect(stdout).to include("lib/invalid/syntax_error.rb")
    expect(stdout).to include("syntax_error")
  end

  it "generates a valid report for an empty scope" do
    stdout, stderr, status = run_in(
      project_fixture("empty_scope"), "analyze", ".", "--format", "html", "--output", "-"
    )

    expect(status.exitstatus).to eq(0)
    expect(stderr).to include("no Ruby files found in scope")
    expect(stdout).to match(/\A<!doctype html>/i)
    expect(stdout).to include("No packages were analyzed.")
    expect(stdout).to include("No files were skipped.")
  end
end
