# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "tmpdir"

RSpec.describe PackageMetrics::Mcp::Request do
  let(:dir) { Dir.mktmpdir }

  after { FileUtils.remove_entry(dir) }

  def build(arguments, mode: :analysis)
    described_class.from(arguments, working_directory: dir, mode: mode)
  end

  def write_config(content)
    path = File.join(dir, ".package_metrics.yml")
    File.write(path, content)
    path
  end

  describe "paths" do
    it "requires paths" do
      expect { build({}) }
        .to raise_error(PackageMetrics::ConfigurationError, /paths is required/)
    end

    it "rejects empty and blank paths" do
      expect { build({ paths: [] }) }
        .to raise_error(PackageMetrics::ConfigurationError, /paths is required/)
      expect { build({ paths: ["  "] }) }
        .to raise_error(PackageMetrics::ConfigurationError, /paths cannot contain empty values/)
    end

    it "replaces configuration-file paths" do
      write_config("paths:\n  - config_path\n")

      expect(build({ paths: ["lib"] }).paths).to eq(["lib"])
    end
  end

  describe "configuration precedence" do
    it "uses the explicit configuration file" do
      path = File.join(dir, "custom.yml")
      File.write(path, "paths:\n  - app\ngrouping: file\n")

      config = build({ paths: ["lib"], config: path })

      expect(config.configuration.grouping).to eq(:file)
      expect(config.configuration.config_path).to eq(path)
    end

    it "discovers .package_metrics.yml in the working directory" do
      write_config("grouping: class\n")

      expect(build({ paths: ["lib"] }).configuration.grouping).to eq(:class)
    end

    it "adds tool exclusions to the file exclusions" do
      write_config("exclude:\n  - \"**/vendor/**\"\n")

      config = build({ paths: ["lib"], exclude: ["**/generated/**"] })

      expect(config.configuration.excludes).to eq(["**/vendor/**", "**/generated/**"])
    end

    it "overrides grouping and thresholds" do
      write_config("grouping: namespace\nthresholds:\n  afferent: 5\n")

      config = build({ paths: ["lib"], grouping: "file", threshold_distance: 0.8,
                       threshold_afferent: 10 })

      expect(config.configuration.grouping).to eq(:file)
      expect(config.configuration.thresholds).to include(distance: 0.8, afferent: 10)
    end

    it "sets the distance threshold from fail_above_distance" do
      config = build({ paths: ["lib"], fail_above_distance: 0.6 })

      expect(config.configuration.fail_above_distance).to eq(0.6)
      expect(config.configuration.thresholds[:distance]).to eq(0.6)
    end

    it "surfaces configuration warnings" do
      write_config("mystery: true\n")

      expect(build({ paths: ["lib"] }).configuration.warnings)
        .to eq(["unknown configuration key: mystery"])
    end

    it "rejects a missing explicit configuration file" do
      expect { build({ paths: ["lib"], config: File.join(dir, "missing.yml") }) }
        .to raise_error(PackageMetrics::ConfigurationError, /configuration file not found/)
    end

    it "rejects a configuration file that is not a mapping" do
      write_config("- lib\n- app\n")

      expect { build({ paths: ["lib"] }) }
        .to raise_error(PackageMetrics::ConfigurationError, /expected a mapping/)
    end

    it "keeps a file-only gate without changing the distance threshold" do
      write_config("fail_above_distance: 0.6\n")

      config = build({ paths: ["lib"] })

      expect(config.configuration.fail_above_distance).to eq(0.6)
      expect(config.configuration.thresholds[:distance]).to be_nil
    end

    it "rejects an invalid grouping" do
      expect { build({ paths: ["lib"], grouping: "module" }) }
        .to raise_error(PackageMetrics::ConfigurationError,
                        "grouping must be one of namespace, file, class")
    end

    it "rejects an out-of-range distance threshold" do
      expect { build({ paths: ["lib"], threshold_distance: 1.5 }) }
        .to raise_error(PackageMetrics::ConfigurationError, /distance threshold/)
    end

    it "rejects a non-numeric distance threshold" do
      expect { build({ paths: ["lib"], threshold_distance: "far" }) }
        .to raise_error(PackageMetrics::ConfigurationError, /must be a number/)
    end

    it "rejects a blank config value" do
      expect { build({ paths: ["lib"], config: "  " }) }
        .to raise_error(PackageMetrics::ConfigurationError, /config cannot be empty/)
    end

    it "rejects blank exclude patterns" do
      expect { build({ paths: ["lib"], exclude: [""] }) }
        .to raise_error(PackageMetrics::ConfigurationError, /exclude patterns/)
    end

    it "rejects an unsupported mode" do
      expect { build({ paths: ["lib"] }, mode: :bogus) }
        .to raise_error(PackageMetrics::ConfigurationError, /unsupported request mode/)
    end

    it "rejects a negative coupling threshold" do
      expect { build({ paths: ["lib"], threshold_efferent: -1 }) }
        .to raise_error(PackageMetrics::ConfigurationError, /efferent threshold/)
    end
  end

  describe "export settings" do
    it "requires a format" do
      expect { build({ paths: ["lib"] }, mode: :export) }
        .to raise_error(PackageMetrics::ConfigurationError, /format is required/)
    end

    it "rejects an unknown format" do
      expect { build({ paths: ["lib"], format: "xml" }, mode: :export) }
        .to raise_error(PackageMetrics::ConfigurationError,
                        "format must be one of summary, json, csv, html")
    end

    it "treats '-' as inline output" do
      request = build({ paths: ["lib"], format: "json", output: "-" }, mode: :export)

      expect(request).to be_inline_output
    end

    it "keeps an explicit destination" do
      request = build({ paths: ["lib"], format: "json", output: "tmp/report.json" },
                      mode: :export)

      expect(request).not_to be_inline_output
      expect(request.output).to eq("tmp/report.json")
    end

    it "rejects a blank destination" do
      expect { build({ paths: ["lib"], format: "json", output: "  " }, mode: :export) }
        .to raise_error(PackageMetrics::ConfigurationError, /output cannot be empty/)
    end

    it "resolves the report title precedence" do
      write_config("report:\n  title: Config title\n")

      explicit = build({ paths: ["lib"], format: "html", report_title: "Tool title" },
                       mode: :export)
      inherited = build({ paths: ["lib"], format: "html" }, mode: :export)

      expect(explicit.report_title).to eq("Tool title")
      expect(inherited.report_title).to eq("Config title")
    end

    it "rejects a blank report title" do
      expect { build({ paths: ["lib"], format: "html", report_title: " " }, mode: :export) }
        .to raise_error(PackageMetrics::ConfigurationError, /report title cannot be empty/)
    end
  end
end
