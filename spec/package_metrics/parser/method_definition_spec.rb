# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Parser::MethodDefinition do
  subject(:method) do
    described_class.new(
      name: "call",
      kind: :instance,
      visibility: :public,
      abstract: true,
      owner_qualified_name: "Billing::Invoice",
      file_path: "lib/billing.rb",
      line: 4
    )
  end

  it "exposes the declared fields" do
    expect(method).to have_attributes(
      name: "call",
      kind: :instance,
      visibility: :public,
      owner_qualified_name: "Billing::Invoice",
      file_path: "lib/billing.rb",
      line: 4
    )
  end

  it "is frozen" do
    expect(method).to be_frozen
  end

  describe "#abstract?" do
    it "returns the computed abstraction" do
      expect(method).to be_abstract
    end
  end

  describe ".abstract_body?" do
    def statements_for(body)
      parsed = Prism.parse(<<~RUBY)
        def example
          #{body}
        end
      RUBY
      parsed.value.statements.body.first.body.body
    end

    it "recognizes raise NotImplementedError" do
      body = statements_for("raise NotImplementedError")

      expect(described_class.abstract_body?(body)).to be(true)
    end

    it "recognizes fail NotImplementedError" do
      expect(described_class.abstract_body?(statements_for("fail NotImplementedError"))).to be(true)
    end

    it "recognizes raise NotImplementedError.new" do
      body = statements_for('raise NotImplementedError.new("subclasses must implement")')

      expect(described_class.abstract_body?(body)).to be(true)
    end

    it "recognizes raise NotImplementedError with a message argument" do
      body = statements_for('raise NotImplementedError, "subclasses must implement"')

      expect(described_class.abstract_body?(body)).to be(true)
    end

    it "rejects concrete bodies" do
      expect(described_class.abstract_body?(statements_for("42"))).to be(false)
    end

    it "rejects empty bodies" do
      expect(described_class.abstract_body?(nil)).to be(false)
    end

    it "rejects bodies with a raise followed by other statements" do
      body = statements_for("raise NotImplementedError\n      42")

      expect(described_class.abstract_body?(body)).to be(false)
    end

    it "rejects raising other errors" do
      expect(described_class.abstract_body?(statements_for("raise ArgumentError"))).to be(false)
    end

    it "recognizes an absolute ::NotImplementedError" do
      body = statements_for("raise ::NotImplementedError")

      expect(described_class.abstract_body?(body)).to be(true)
    end

    it "rejects raising a non-constant value" do
      body = statements_for('raise "not abstract"')

      expect(described_class.abstract_body?(body)).to be(false)
    end

    it "accepts a single statement node" do
      node = Prism.parse("raise NotImplementedError").value.statements.body.first

      expect(described_class.abstract_body?(node)).to be(true)
    end
  end
end
