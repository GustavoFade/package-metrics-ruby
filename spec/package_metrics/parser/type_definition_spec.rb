# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Parser::TypeDefinition do
  subject(:type) { build(:type_definition) }

  it "exposes the declared fields" do
    expect(type).to have_attributes(
      qualified_name: "Billing::Invoice",
      kind: :class,
      namespace: "Billing",
      file_path: "lib/billing.rb",
      line: 3
    )
  end

  it "is frozen" do
    expect(type).to be_frozen
  end

  it "has a readable inspect" do
    expect(type.inspect).to include("Billing::Invoice", "class")
  end

  describe "#anonymous?" do
    it "is false for a named type" do
      expect(type).not_to be_anonymous
    end

    it "is true when there is no qualified name" do
      anonymous = build(:type_definition, :anonymous)

      expect(anonymous).to be_anonymous
    end
  end

  describe "#counts_as_type?" do
    it "is true for regular types" do
      expect(type).to be_counts_as_type
    end

    it "is false for namespace-only modules" do
      namespace = build(:type_definition, :namespace_only)

      expect(namespace).not_to be_counts_as_type
    end
  end

  describe "identity" do
    it "identifies named types by qualified name" do
      other = build(:type_definition, line: 99)

      expect(type).to eq(other)
      expect(type.hash).to eq(other.hash)
    end

    it "identifies anonymous types by synthetic id" do
      first = build(:type_definition, :anonymous, synthetic_id: "lib/a.rb:1:0")
      second = build(:type_definition, :anonymous, synthetic_id: "lib/a.rb:1:0", line: 8)
      different = build(:type_definition, :anonymous, synthetic_id: "lib/a.rb:9:0")

      expect(first).to eq(second)
      expect(first).not_to eq(different)
    end
  end

  describe "#merge" do
    it "aggregates reopened declarations and keeps the class concrete" do
      first = build(
        :type_definition,
        abstract_instance_methods: 1,
        concrete_public_instance_methods: 0,
        abstract: true
      )
      second = build(
        :type_definition,
        file_path: "lib/reopened.rb",
        abstract_instance_methods: 0,
        concrete_public_instance_methods: 1,
        abstract: false
      )

      merged = first.merge(second)

      expect(merged.abstract_instance_methods).to eq(1)
      expect(merged.concrete_public_instance_methods).to eq(1)
      expect(merged).not_to be_abstract
    end

    it "keeps modules abstract" do
      first = build(:type_definition, kind: :module, abstract: true)
      second = build(:type_definition, kind: :module, file_path: "lib/other.rb", abstract: true)

      expect(first.merge(second)).to be_abstract
    end

    it "stops being namespace-only when a reopening declares methods" do
      namespace = build(:type_definition, :namespace_only)
      concrete = build(:type_definition, namespace_only: false)

      expect(namespace.merge(concrete)).to be_counts_as_type
    end

    it "rejects merging different identities" do
      other = build(:type_definition, qualified_name: "Other")

      expect { type.merge(other) }.to raise_error(ArgumentError)
    end
  end
end
