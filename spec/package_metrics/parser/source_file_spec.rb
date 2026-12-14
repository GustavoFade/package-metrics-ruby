# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

RSpec.describe PackageMetrics::Parser::SourceFile do
  let(:dir) { Dir.mktmpdir }

  after { FileUtils.remove_entry(dir) }

  def source_file(name)
    described_class.new(absolute_path: File.join(dir, name), relative_path: name)
  end

  it "starts pending" do
    file = source_file("example.rb")

    expect(file.status).to eq(:pending)
    expect(file.skip_reason).to be_nil
  end

  describe "#read" do
    it "returns the UTF-8 content and marks the file analyzed" do
      File.write(File.join(dir, "good.rb"), "# frozen_string_literal: true\nmodule Good; end\n")

      file = source_file("good.rb")
      content = file.read

      expect(content).to include("module Good")
      expect(file.status).to eq(:analyzed)
      expect(file.skip_reason).to be_nil
    end

    it "marks an unreadable file as a read error without leaking the absolute path" do
      file = source_file("missing.rb")

      expect(file.read).to be_nil
      expect(file.status).to eq(:skipped)
      expect(file.skip_reason).to eq(:read_error)
      expect(file.error_message).not_to include(dir)
    end

    it "marks invalid encoding as an encoding error" do
      File.binwrite(File.join(dir, "broken.rb"), "# encoding: UTF-8\n\xFF\xFE\n".b)

      file = source_file("broken.rb")

      expect(file.read).to be_nil
      expect(file.status).to eq(:skipped)
      expect(file.skip_reason).to eq(:encoding_error)
    end
  end

  describe "#mark_skipped" do
    it "records the reason and a sanitized message" do
      file = source_file("syntax.rb")

      file.mark_skipped(:syntax_error, "unexpected token")

      expect(file.status).to eq(:skipped)
      expect(file).to be_skipped
      expect(file.skip_reason).to eq(:syntax_error)
      expect(file.error_message).to eq("unexpected token")
    end
  end
end
