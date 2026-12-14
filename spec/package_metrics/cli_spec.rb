# frozen_string_literal: true

require "spec_helper"
require "stringio"

RSpec.describe PackageMetrics::CLI do
  let(:stdout) { StringIO.new }
  let(:stderr) { StringIO.new }

  def run(args)
    described_class.run(args, stdout: stdout, stderr: stderr)
  end

  describe "--version" do
    it "prints the gem version" do
      expect(run(["--version"])).to eq(0)
      expect(stdout.string).to include(PackageMetrics::VERSION)
    end
  end

  describe "--help" do
    it "prints usage on stdout" do
      expect(run(["--help"])).to eq(0)
      expect(stdout.string).to include("package-metrics analyze")
    end
  end

  describe "analyze" do
    it "prints the terminal summary on stdout" do
      path = project_fixture("clean_layers").join("lib").to_s

      expect(run(["analyze", path])).to eq(0)
      expect(stdout.string).to include("Packages: 4")
      expect(stdout.string).to include("CleanLayers::Domain")
      expect(stderr.string).to be_empty
    end

    it "warns about skipped files on stderr" do
      path = project_fixture("invalid_files").join("lib").to_s

      expect(run(["analyze", path])).to eq(0)
      expect(stderr.string).to include("lib/invalid/syntax_error.rb")
      expect(stdout.string).to include("Invalid::Good")
    end

    it "warns about an empty scope on stderr and exits zero" do
      path = project_fixture("empty_scope").to_s

      expect(run(["analyze", path])).to eq(0)
      expect(stderr.string).to include("no Ruby files found in scope")
    end

    it "exits with 2 for a nonexistent path" do
      expect(run(["analyze", "does/not/exist"])).to eq(2)
      expect(stderr.string).to include("path not found")
    end

    it "exits with 2 when no paths are given" do
      expect(run(["analyze"])).to eq(2)
      expect(stderr.string).to include("no paths")
    end
  end

  it "exits with 2 for an unknown command" do
    expect(run(["frobnicate"])).to eq(2)
    expect(stderr.string).to include("unknown command")
  end

  it "prints help when invoked without arguments" do
    expect(run([])).to eq(0)
    expect(stdout.string).to include("Usage")
  end
end
