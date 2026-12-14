# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Graph::LoadTargetResolver do
  subject(:resolver) do
    described_class.new(
      root: "/project",
      analysis_paths: ["lib"],
      relative_paths: relative_paths
    )
  end

  let(:relative_paths) do
    %w[
      lib/loads/base.rb
      lib/loads/with/base.rb
      lib/loads/with/relative_user.rb
      lib/loads/with/require_user.rb
      lib/loads/with/all_user.rb
      lib/loads/ambiguous/one/target.rb
      lib/loads/ambiguous/two/target.rb
      lib/loads/relative_user.rb
      lib/core.rb
    ]
  end

  def directive(kind:, raw_path:, file_path: "lib/loads/with/relative_user.rb")
    PackageMetrics::Parser::LoadDirective.new(
      kind: kind, raw_path: raw_path, file_path: file_path, line: 1
    )
  end

  describe "require_relative" do
    it "resolves an exact path from the requiring file directory" do
      resolved = resolver.resolve(
        directive(kind: :require_relative, raw_path: "base")
      )

      expect(resolved.resolution).to eq(:exact)
      expect(resolved.resolved_paths).to eq(["lib/loads/with/base.rb"])
    end

    it "accepts an explicit .rb suffix and normalizes parent segments" do
      resolved = resolver.resolve(
        directive(kind: :require_relative, raw_path: "../core.rb",
                  file_path: "lib/loads/relative_user.rb")
      )

      expect(resolved.resolution).to eq(:exact)
      expect(resolved.resolved_paths).to eq(["lib/core.rb"])
    end

    it "leaves an out-of-scope target unresolved" do
      resolved = resolver.resolve(
        directive(kind: :require_relative, raw_path: "missing")
      )

      expect(resolved.resolution).to eq(:unresolved)
      expect(resolved.resolved_paths).to be_empty
    end
  end

  describe "require" do
    it "resolves an exact match under an analysis root" do
      resolved = resolver.resolve(
        directive(kind: :require, raw_path: "loads/with/base")
      )

      expect(resolved.resolution).to eq(:exact)
      expect(resolved.resolved_paths).to eq(["lib/loads/with/base.rb"])
    end

    it "resolves a unique suffix match" do
      resolved = resolver.resolve(
        directive(kind: :require, raw_path: "with/base")
      )

      expect(resolved.resolution).to eq(:suffix)
      expect(resolved.resolved_paths).to eq(["lib/loads/with/base.rb"])
    end

    it "leaves an ambiguous suffix unresolved" do
      resolved = resolver.resolve(
        directive(kind: :require, raw_path: "target")
      )

      expect(resolved.resolution).to eq(:unresolved)
      expect(resolved.resolved_paths).to be_empty
    end

    it "leaves an external target unresolved" do
      resolved = resolver.resolve(
        directive(kind: :require, raw_path: "json")
      )

      expect(resolved.resolution).to eq(:unresolved)
    end

    it "normalizes an absolute path against the analysis root" do
      resolved = resolver.resolve(
        directive(kind: :require, raw_path: "/project/lib/core")
      )

      expect(resolved.resolution).to eq(:exact)
      expect(resolved.resolved_paths).to eq(["lib/core.rb"])
    end
  end

  describe "require_all" do
    it "expands the requiring file directory" do
      resolved = resolver.resolve(
        directive(kind: :require_all, raw_path: ".",
                  file_path: "lib/loads/with/all_user.rb")
      )

      expect(resolved.resolution).to eq(:directory)
      expect(resolved.resolved_paths).to eq(
        %w[
          lib/loads/with/all_user.rb
          lib/loads/with/base.rb
          lib/loads/with/relative_user.rb
          lib/loads/with/require_user.rb
        ]
      )
    end

    it "expands a directory under an analysis root" do
      resolved = resolver.resolve(
        directive(kind: :require_all, raw_path: "loads", file_path: "lib/all.rb")
      )

      expect(resolved.resolution).to eq(:directory)
      expect(resolved.resolved_paths).to include("lib/loads/base.rb")
    end

    it "leaves an unknown directory unresolved" do
      resolved = resolver.resolve(
        directive(kind: :require_all, raw_path: "nowhere", file_path: "lib/all.rb")
      )

      expect(resolved.resolution).to eq(:unresolved)
    end
  end

  it "marks dynamic directives without touching the filesystem" do
    resolved = resolver.resolve(
      directive(kind: :require, raw_path: nil)
    )

    expect(resolved.resolution).to eq(:dynamic)
    expect(resolved.resolved_paths).to be_empty
  end
end
