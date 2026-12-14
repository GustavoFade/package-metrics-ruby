# frozen_string_literal: true

require "spec_helper"
require "open3"
require "rbconfig"

RSpec.describe "CLI end to end" do
  let(:project) { project_fixture("clean_layers") }

  def run_cli(*arguments)
    binary = File.expand_path("../../bin/package-metrics", __dir__)
    Open3.capture3(RbConfig.ruby, binary, *arguments, chdir: project.to_s)
  end

  it "matches the JSON golden file" do
    stdout, stderr, status = run_cli("analyze", "lib", "--format", "json", "--output", "-")
    expected = File.read(fixture_path("expected", "clean_layers.json"))

    expect(status.exitstatus).to eq(0)
    expect(stderr).to be_empty
    expect(stdout).to eq(expected)
  end

  it "matches the CSV golden file" do
    stdout, stderr, status = run_cli("analyze", "lib", "--format", "csv", "--output", "-")
    expected = File.read(fixture_path("expected", "clean_layers.csv"))

    expect(status.exitstatus).to eq(0)
    expect(stderr).to be_empty
    expect(stdout).to eq(expected)
  end

  it "matches the HTML golden file" do
    stdout, stderr, status = run_cli("analyze", "lib", "--format", "html", "--output", "-")
    expected = File.read(fixture_path("expected", "clean_layers.html"))

    expect(status.exitstatus).to eq(0)
    expect(stderr).to be_empty
    expect(stdout).to eq(expected)
  end

  it "produces identical HTML across runs" do
    first, = run_cli("analyze", "lib", "--format", "html", "--output", "-")
    second, = run_cli("analyze", "lib", "--format", "html", "--output", "-")

    expect(first).to eq(second)
  end

  it "records an absolute input path exactly as provided" do
    absolute = project.join("lib").to_s
    stdout, = run_cli("analyze", absolute, "--format", "html", "--output", "-")

    expect(stdout).to include(absolute)
  end

  it "produces identical JSON across runs" do
    first, = run_cli("analyze", "lib", "--format", "json", "--output", "-")
    second, = run_cli("analyze", "lib", "--format", "json", "--output", "-")

    expect(first).to eq(second)
  end

  it "signals the distance gate with exit code 1" do
    _stdout, _stderr, status = run_cli("analyze", "lib", "--fail-above-distance", "0.4")

    expect(status.exitstatus).to eq(1)
  end
end
