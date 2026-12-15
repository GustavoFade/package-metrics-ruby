# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

RSpec.describe PackageMetrics::Configuration do
  let(:dir) { Dir.mktmpdir }

  after { FileUtils.remove_entry(dir) }

  def write_config(content, name: ".package_metrics.yml")
    path = File.join(dir, name)
    File.write(path, content)
    path
  end

  describe ".load" do
    it "loads an explicit configuration file" do
      path = write_config("paths:\n  - lib\n")

      expect(described_class.load(path: path).paths).to eq(["lib"])
    end

    it "discovers .package_metrics.yml in the working directory" do
      write_config("paths:\n  - app\n")

      expect(described_class.load(working_directory: dir).paths).to eq(["app"])
    end

    it "returns defaults when no configuration file exists" do
      empty = Dir.mktmpdir

      begin
        config = described_class.load(working_directory: empty)
        expect(config.paths).to eq([])
        expect(config.grouping).to eq(:namespace)
      ensure
        FileUtils.remove_entry(empty)
      end
    end

    it "raises when an explicit file is missing" do
      expect { described_class.load(path: File.join(dir, "missing.yml")) }
        .to raise_error(PackageMetrics::ConfigurationError, /configuration file not found/)
    end
  end

  describe ".load_file" do
    it "loads paths, exclusions, grouping, and thresholds" do
      path = write_config(<<~YAML)
        paths:
          - lib
          - app
        exclude:
          - "**/spec/**"
        grouping: file
        thresholds:
          distance: 0.7
          afferent: 20
          efferent: 5
      YAML

      config = described_class.load_file(path)

      expect(config.paths).to eq(%w[lib app])
      expect(config.excludes).to eq(["**/spec/**"])
      expect(config.grouping).to eq(:file)
      expect(config.thresholds).to eq(distance: 0.7, afferent: 20, efferent: 5)
      expect(config.config_path).to eq(path)
    end

    it "applies defaults for missing fields" do
      config = described_class.load_file(write_config("paths:\n  - lib\n"))

      expect(config.grouping).to eq(:namespace)
      expect(config.excludes).to eq([])
      expect(config.thresholds).to eq(distance: nil, afferent: nil, efferent: nil)
      expect(config.fail_above_distance).to be_nil
    end

    it "treats an empty file as defaults" do
      config = described_class.load_file(write_config(""))

      expect(config.paths).to eq([])
      expect(config.grouping).to eq(:namespace)
    end

    it "raises for invalid YAML" do
      path = write_config("paths: [lib\n")

      expect { described_class.load_file(path) }
        .to raise_error(PackageMetrics::ConfigurationError, /invalid configuration/)
    end

    it "raises when an explicit file is missing" do
      expect { described_class.load_file(File.join(dir, "missing.yml")) }
        .to raise_error(PackageMetrics::ConfigurationError, /configuration file not found/)
    end

    it "warns about unknown keys without aborting" do
      path = write_config("paths:\n  - lib\nmystery: true\n")

      config = described_class.load_file(path)

      expect(config.warnings).to eq(["unknown configuration key: mystery"])
    end

    it "loads the report title and output" do
      path = write_config(<<~YAML)
        paths:
          - lib
        report:
          title: "  Demo report  "
          output: tmp/package_metrics/report.html
      YAML

      config = described_class.load_file(path)

      expect(config.report_title).to eq("Demo report")
      expect(config.report_output).to eq("tmp/package_metrics/report.html")
      expect(config.warnings).to be_empty
    end

    it "accepts a dash as the report output" do
      path = write_config("paths:\n  - lib\nreport:\n  output: \"-\"\n")

      expect(described_class.load_file(path).report_output).to eq("-")
    end

    it "raises when report is not a mapping" do
      path = write_config("paths:\n  - lib\nreport: not-a-mapping\n")

      expect { described_class.load_file(path) }
        .to raise_error(PackageMetrics::ConfigurationError,
                        "invalid configuration: report must be a mapping")
    end

    it "raises for an empty report title" do
      path = write_config("paths:\n  - lib\nreport:\n  title: \"  \"\n")

      expect { described_class.load_file(path) }
        .to raise_error(PackageMetrics::ConfigurationError, "report title cannot be empty")
    end

    it "raises for a non-string report output" do
      path = write_config("paths:\n  - lib\nreport:\n  output: 12\n")

      expect { described_class.load_file(path) }
        .to raise_error(PackageMetrics::ConfigurationError, "report output cannot be empty")
    end

    it "warns about unknown report keys" do
      path = write_config("paths:\n  - lib\nreport:\n  mystery: true\n")

      config = described_class.load_file(path)

      expect(config.warnings).to eq(["unknown report configuration key: mystery"])
    end
  end

  describe "validation" do
    it "requires at least one path in the effective configuration" do
      expect { described_class.default.validate_paths! }
        .to raise_error(PackageMetrics::ConfigurationError, /paths/)
    end

    it "rejects an unknown grouping" do
      expect { described_class.new(paths: ["lib"], grouping: :galaxy) }
        .to raise_error(PackageMetrics::ConfigurationError, /grouping/)
    end

    it "rejects a distance outside [0, 1]" do
      expect { described_class.new(paths: ["lib"], thresholds: { distance: 1.5 }) }
        .to raise_error(PackageMetrics::ConfigurationError, /distance/)
    end

    it "rejects negative couplings" do
      expect { described_class.new(paths: ["lib"], thresholds: { afferent: -1 }) }
        .to raise_error(PackageMetrics::ConfigurationError, /afferent/)
      expect { described_class.new(paths: ["lib"], thresholds: { efferent: -2 }) }
        .to raise_error(PackageMetrics::ConfigurationError, /efferent/)
    end

    it "rejects a non-integer coupling" do
      expect { described_class.new(paths: ["lib"], thresholds: { efferent: 1.5 }) }
        .to raise_error(PackageMetrics::ConfigurationError, /efferent/)
    end

    it "rejects a non-numeric distance" do
      expect { described_class.new(paths: ["lib"], thresholds: { distance: "abc" }) }
        .to raise_error(PackageMetrics::ConfigurationError, /distance/)
    end

    it "rejects a config that is not a Hash or Configuration" do
      expect { described_class.resolve(["lib"], 42) }
        .to raise_error(PackageMetrics::ConfigurationError, /config must be/)
    end
  end

  describe ".from_hash" do
    it "accepts programmatic overrides" do
      config = described_class.from_hash(
        grouping: :class,
        exclude: ["**/spec/**"],
        thresholds: { distance: 0.6 },
        fail_above_distance: 0.6
      )

      expect(config.grouping).to eq(:class)
      expect(config.excludes).to eq(["**/spec/**"])
      expect(config.thresholds[:distance]).to eq(0.6)
      expect(config.fail_above_distance).to eq(0.6)
    end

    it "raises for an unknown key" do
      expect { described_class.from_hash(mystery: true) }
        .to raise_error(PackageMetrics::ConfigurationError, /unknown configuration key: mystery/)
    end

    it "rejects the report section in a programmatic hash" do
      expect { described_class.from_hash(report: { title: "Demo" }) }
        .to raise_error(PackageMetrics::ConfigurationError, /unknown configuration key: report/)
    end

    it "accepts string keys" do
      config = described_class.from_hash("grouping" => "file")

      expect(config.grouping).to eq(:file)
    end
  end

  describe "#with_overrides" do
    it "applies CLI precedence: paths replace, excludes add, scalars replace" do
      base = described_class.new(
        paths: ["lib"], excludes: ["a/**"], grouping: :namespace,
        thresholds: { distance: 0.7, afferent: 10 }
      )

      merged = base.with_overrides(
        paths: ["app"], excludes: ["b/**"], grouping: :file,
        thresholds: { distance: 0.5 }
      )

      expect(merged.paths).to eq(["app"])
      expect(merged.excludes).to eq(["a/**", "b/**"])
      expect(merged.grouping).to eq(:file)
      expect(merged.thresholds).to eq(distance: 0.5, afferent: 10, efferent: nil)
    end

    it "keeps base paths when no replacement is given" do
      base = described_class.new(paths: ["lib"])

      expect(base.with_overrides(excludes: ["x"]).paths).to eq(["lib"])
    end

    it "enables the gate and sets the distance threshold" do
      merged = described_class.default.with_overrides(
        paths: ["lib"], fail_above_distance: 0.7
      )

      expect(merged.fail_above_distance).to eq(0.7)
    end

    it "carries the report title and output through overrides" do
      base = described_class.new(
        paths: ["lib"], report_title: "Base title", report_output: "base.html"
      )

      merged = base.with_overrides(paths: ["app"])

      expect(merged.report_title).to eq("Base title")
      expect(merged.report_output).to eq("base.html")
    end
  end
end
