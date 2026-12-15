# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "tmpdir"

RSpec.describe PackageMetrics::Mcp::PathValidator do
  subject(:validator) { described_class.new(root: dir, paths: paths) }

  let(:dir) { Dir.mktmpdir }
  let(:paths) { ["lib"] }

  after { FileUtils.remove_entry(dir) }

  def write(path, content = "module Example\nend\n")
    full = File.join(dir, path)
    FileUtils.mkdir_p(File.dirname(full))
    File.write(full, content)
    full
  end

  describe "#call" do
    it "accepts a directory containing Ruby files" do
      write("lib/example.rb")

      expect { validator.call }.not_to raise_error
    end

    it "accepts a direct .rb file" do
      path = write("example.rb")
      validator = described_class.new(root: dir, paths: [path])

      expect { validator.call }.not_to raise_error
    end

    it "rejects empty paths" do
      validator = described_class.new(root: dir, paths: [])

      expect { validator.call }
        .to raise_error(PackageMetrics::ConfigurationError, /paths cannot be empty/)
    end

    it "rejects a missing path" do
      validator = described_class.new(root: dir, paths: ["missing"])

      expect { validator.call }
        .to raise_error(PackageMetrics::PathError, "path not found: missing")
    end

    it "rejects a file that is not Ruby" do
      write("README.md")

      validator = described_class.new(root: dir, paths: ["README.md"])

      expect { validator.call }
        .to raise_error(PackageMetrics::PathError, /not a Ruby file: README\.md/)
    end

    it "rejects a directory without Ruby files" do
      FileUtils.mkdir_p(File.join(dir, "empty"))

      validator = described_class.new(root: dir, paths: ["empty"])

      expect { validator.call }
        .to raise_error(PackageMetrics::PathError, /no Ruby files found/)
    end

    it "tolerates an empty directory alongside a path with Ruby files" do
      write("lib/example.rb")
      FileUtils.mkdir_p(File.join(dir, "empty"))

      validator = described_class.new(root: dir, paths: %w[empty lib])

      expect { validator.call }.not_to raise_error
    end
  end
end
