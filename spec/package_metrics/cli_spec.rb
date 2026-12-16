# frozen_string_literal: true

require "spec_helper"
require "stringio"
require "tmpdir"
require "json"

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
      expect(stdout.string).to include("html")
    end

    it "lists the mcp command" do
      expect(run(["--help"])).to eq(0)
      expect(stdout.string).to include("package-metrics mcp")
    end
  end

  describe "mcp" do
    it "dispatches lazily to the MCP command" do
      require "package_metrics/mcp"
      allow(PackageMetrics::Mcp::Command).to receive(:run).and_return(0)

      expect(run(["mcp", "--help"])).to eq(0)
      expect(PackageMetrics::Mcp::Command).to have_received(:run)
        .with(["--help"], stdout: stdout, stderr: stderr)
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

  describe "exports" do
    let(:lib_path) { project_fixture("clean_layers").join("lib").to_s }

    around do |example|
      Dir.mktmpdir { |dir| Dir.chdir(dir) { example.run } }
    end

    it "writes JSON to stdout with --output -" do
      expect(run(["analyze", lib_path, "--format", "json", "--output", "-"])).to eq(0)
      expect(JSON.parse(stdout.string)["schema_version"]).to eq("1.0")
    end

    it "writes CSV to a file, creating missing parent directories" do
      destination = File.join(Dir.pwd, "custom", "dir", "report.csv")

      expect(
        run(["analyze", lib_path, "--format", "csv", "--output", destination])
      ).to eq(0)
      expect(File).to exist(destination)
      expect(File.read(destination).lines.first).to start_with("package,type_count")
    end

    it "writes the default destination for exports" do
      expect(run(["analyze", lib_path, "--format", "json"])).to eq(0)
      expect(File).to exist("tmp/package_metrics/report.json")
      expect(stdout.string).to be_empty
    end

    it "writes the default HTML report destination" do
      expect(run(["analyze", lib_path, "--format", "html"])).to eq(0)
      report = File.read("tmp/package_metrics/report.html")

      expect(report).to match(/\A<!doctype html>/i)
      expect(report).to include("CleanLayers::Domain")
      expect(stdout.string).to be_empty
    end

    it "writes the HTML report to stdout with --output -" do
      expect(run(["analyze", lib_path, "--format", "html", "--output", "-"])).to eq(0)
      expect(stdout.string).to match(/\A<!doctype html>/i)
      expect(stdout.string).to include("PackageMetrics — Architecture report")
    end

    it "writes a valid HTML report for an empty scope" do
      empty_path = project_fixture("empty_scope").to_s

      expect(run(["analyze", empty_path, "--format", "html"])).to eq(0)
      expect(stderr.string).to include("no Ruby files found in scope")
      expect(File.read("tmp/package_metrics/report.html"))
        .to include("No packages were analyzed.")
    end

    it "accepts --report-title for the HTML report" do
      run(["analyze", lib_path, "--format", "html", "--output", "-",
           "--report-title", "Custom title"])

      expect(stdout.string).to include("<title>Custom title</title>")
    end

    it "rejects an empty --report-title" do
      exit_code = run(["analyze", lib_path, "--format", "html", "--output", "-",
                       "--report-title", ""])

      expect(exit_code).to eq(2)
      expect(stderr.string).to include("report title cannot be empty")
    end

    it "reports an unwritable destination cleanly for every format" do
      File.write("blocker", "not a directory")
      destination = File.join(Dir.pwd, "blocker", "report.html")

      expect(run(["analyze", lib_path, "--format", "html", "--output", destination])).to eq(2)
      expect(run(["analyze", lib_path, "--format", "json", "--output", destination])).to eq(2)

      expect(stderr.string.scan("cannot write #{destination}").length).to eq(2)
      expect(stderr.string).not_to include("from ")
    end

    it "rejects an unknown format" do
      expect(run(["analyze", lib_path, "--format", "xml"])).to eq(2)
      expect(stderr.string).to include("unsupported format")
    end
  end

  describe "thresholds and the CI gate" do
    let(:lib_path) { project_fixture("clean_layers").join("lib").to_s }

    it "exits with 1 when a package exceeds --fail-above-distance" do
      expect(run(["analyze", lib_path, "--fail-above-distance", "0.4"])).to eq(1)
    end

    it "exits with 0 when no package exceeds --fail-above-distance" do
      expect(run(["analyze", lib_path, "--fail-above-distance", "0.6"])).to eq(0)
    end

    it "reports Ca and Ce thresholds without changing the exit code" do
      exit_code = run(
        ["analyze", lib_path, "--threshold-afferent", "0", "--threshold-efferent", "0"]
      )

      expect(exit_code).to eq(0)
    end

    it "prints the effective thresholds and per-package status" do
      run(
        ["analyze", lib_path, "--thresholds", "--threshold-distance", "0.7",
         "--threshold-afferent", "20", "--threshold-efferent", "20"]
      )

      expect(stdout.string).to include("Thresholds:")
      expect(stdout.string).to include("distance: 0.7")
      expect(stdout.string).to include("CleanLayers::Domain")
      expect(stdout.string).to include("not_configured").or include("ok")
    end

    it "validates threshold ranges" do
      expect(run(["analyze", lib_path, "--threshold-distance", "2.0"])).to eq(2)
      expect(stderr.string).to include("distance threshold")
    end
  end

  describe "configuration" do
    around do |example|
      Dir.mktmpdir do |dir|
        Dir.chdir(dir) do
          FileUtils.cp_r(project_fixture("clean_layers").join("lib"), "lib")
          FileUtils.mkdir_p("empty")
          example.run
        end
      end
    end

    it "uses the explicit --config file" do
      File.write("custom.yml", "paths:\n  - lib\n")

      expect(run(["analyze", "--config", "custom.yml"])).to eq(0)
      expect(stdout.string).to include("Packages: 4")
    end

    it "exits with 2 when the explicit config file is missing" do
      expect(run(["analyze", "--config", "missing.yml"])).to eq(2)
      expect(stderr.string).to include("configuration file not found")
    end

    it "discovers .package_metrics.yml in the working directory" do
      File.write(".package_metrics.yml", "paths:\n  - lib\n")

      expect(run(["analyze"])).to eq(0)
      expect(stdout.string).to include("Packages: 4")
    end

    it "lets positional paths replace the file paths" do
      File.write(".package_metrics.yml", "paths:\n  - empty\n")

      expect(run(%w[analyze lib])).to eq(0)
      expect(stdout.string).to include("Packages: 4")
    end

    it "adds --exclude patterns to the file exclusions" do
      File.write(
        ".package_metrics.yml",
        "paths:\n  - lib\nexclude:\n  - \"**/domain.rb\"\n"
      )

      run(["analyze", "--exclude", "**/application.rb"])

      expect(stdout.string).not_to include("CleanLayers::Domain")
      expect(stdout.string).not_to include("CleanLayers::Application")
    end

    it "overrides the grouping level from the CLI" do
      File.write(".package_metrics.yml", "paths:\n  - lib\ngrouping: namespace\n")

      run(["analyze", "--grouping", "file"])

      expect(stdout.string).to include("(grouping: file)")
      expect(stdout.string).to include("lib/clean_layers/domain.rb")
    end

    it "applies thresholds from the file" do
      File.write(
        ".package_metrics.yml",
        "paths:\n  - lib\nthresholds:\n  distance: 0.4\n"
      )

      run(["analyze"])

      expect(stdout.string).to include("Above threshold: 2")
    end

    it "warns and exits zero when exclusions remove the entire scope" do
      File.write(
        ".package_metrics.yml",
        "paths:\n  - lib\nexclude:\n  - \"**/*.rb\"\n"
      )

      expect(run(["analyze"])).to eq(0)
      expect(stderr.string).to include("no Ruby files found in scope")
    end

    it "rejects an unknown grouping level" do
      expect(run(["analyze", "lib", "--grouping", "galaxy"])).to eq(2)
      expect(stderr.string).to include("grouping")
    end

    it "uses report.title and report.output from the file" do
      File.write(
        ".package_metrics.yml",
        "paths:\n  - lib\nreport:\n  title: From file\n  output: configured.html\n"
      )

      expect(run(["analyze", "--format", "html"])).to eq(0)
      expect(File.read("configured.html")).to include("<title>From file</title>")
    end

    it "lets the CLI override report.title and report.output" do
      File.write(
        ".package_metrics.yml",
        "paths:\n  - lib\nreport:\n  title: From file\n  output: configured.html\n"
      )

      exit_code = run(["analyze", "--format", "html", "--report-title", "Override",
                       "--output", "override.html"])

      expect(exit_code).to eq(0)
      expect(File.read("override.html")).to include("<title>Override</title>")
      expect(File).not_to exist("configured.html")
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
