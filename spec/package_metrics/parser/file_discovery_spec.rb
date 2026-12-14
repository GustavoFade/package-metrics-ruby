# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

RSpec.describe PackageMetrics::Parser::FileDiscovery do
  subject(:discovery) { described_class.new(root: root, paths: ["lib"], excludes: excludes) }

  let(:root) { Pathname.new(Dir.mktmpdir) }
  let(:excludes) { [] }

  after { FileUtils.remove_entry(root) }

  def write(relative_path, content = "module Example; end\n")
    path = root.join(relative_path)
    FileUtils.mkdir_p(path.dirname)
    File.write(path, content)
  end

  it "discovers Ruby files sorted by relative path" do
    write("lib/b.rb")
    write("lib/a.rb")
    write("lib/nested/c.rb")
    write("lib/notes.txt")

    relative = discovery.call.map(&:relative_path)

    expect(relative).to eq(["lib/a.rb", "lib/b.rb", "lib/nested/c.rb"])
  end

  it "deduplicates overlapping paths by absolute path" do
    write("lib/a.rb")
    write("lib/nested/b.rb")

    overlapping = described_class.new(root: root, paths: ["lib", "lib/nested"])
    relative = overlapping.call.map(&:relative_path)

    expect(relative).to eq(["lib/a.rb", "lib/nested/b.rb"])
  end

  context "with exclusions" do
    let(:excludes) { ["**/spec/**", "lib/generated/**"] }

    it "removes matching relative paths" do
      write("lib/a.rb")
      write("lib/spec/a_spec.rb")
      write("lib/generated/schema.rb")

      relative = discovery.call.map(&:relative_path)

      expect(relative).to eq(["lib/a.rb"])
    end
  end

  it "accepts an explicit file path" do
    write("lib/a.rb")
    write("lib/b.rb")

    relative = described_class.new(root: root, paths: ["lib/a.rb"]).call.map(&:relative_path)

    expect(relative).to eq(["lib/a.rb"])
  end

  it "returns an empty list when the scope has no Ruby files" do
    write("lib/readme.md")

    expect(discovery.call).to be_empty
  end

  it "ignores a nonexistent path" do
    expect(described_class.new(root: root, paths: ["missing"]).call).to be_empty
  end
end
