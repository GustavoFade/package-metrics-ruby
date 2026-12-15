# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "tmpdir"

RSpec.describe PackageMetrics::Mcp::DestinationWriter do
  subject(:writer) { described_class.new(destination: destination) }

  let(:dir) { Dir.mktmpdir }
  let(:destination) { File.join(dir, "report.json") }

  after { FileUtils.remove_entry(dir) }

  describe "#call" do
    it "writes the content atomically and returns its byte size" do
      content = "{\"schema_version\":\"1.0\"}\n"

      expect(writer.call(content)).to eq(content.bytesize)
      expect(File.read(destination)).to eq(content)
    end

    it "creates missing parent directories" do
      nested = File.join(dir, "deep", "nested", "report.json")

      described_class.new(destination: nested).call("content")

      expect(File.read(nested)).to eq("content")
    end

    it "replaces an existing destination" do
      File.write(destination, "old")

      writer.call("new")

      expect(File.read(destination)).to eq("new")
    end

    it "leaves no temporary files behind" do
      writer.call("content")

      expect(Dir.children(dir)).to eq(["report.json"])
    end

    it "keeps the destination complete under concurrent writes" do
      first = "a" * 64_000
      second = "b" * 64_000
      writers = [first, second].map do |content|
        Thread.new { described_class.new(destination: destination).call(content) }
      end
      writers.each(&:join)

      expect(File.read(destination)).to eq(first).or eq(second)
      expect(Dir.children(dir)).to eq(["report.json"])
    end

    it "raises a WriteError without leaving a partial artifact" do
      blocker = File.join(dir, "blocker")
      File.write(blocker, "not a directory")
      unwritable = described_class.new(destination: File.join(blocker, "report.json"))

      expect { unwritable.call("content") }
        .to raise_error(described_class::WriteError, %r{cannot write .*blocker/report\.json})
      expect(File.read(blocker)).to eq("not a directory")
    end

    it "ignores cleanup failures and reports the original write error" do
      destination = File.join(dir, "directory")
      Dir.mkdir(destination)
      allow(File).to receive(:delete).and_raise(Errno::EACCES)

      expect { described_class.new(destination: destination).call("content") }
        .to raise_error(described_class::WriteError, /cannot write/)
    end
  end
end
