# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Parser::Visitor do
  def visit(source, relative_path: "lib/example.rb")
    visitor = described_class.new(relative_path: relative_path)
    Prism.parse(source, filepath: relative_path).value.accept(visitor)
    visitor
  end

  def type_named(visitor, qualified_name)
    visitor.types.find { |type| type.qualified_name == qualified_name }
  end

  describe "type definitions" do
    it "extracts nested classes and modules with their namespaces" do
      visitor = visit(<<~RUBY)
        module Billing
          class Invoice
          end

          module Support
            def help
              "help"
            end
          end
        end
      RUBY

      billing = type_named(visitor, "Billing")
      invoice = type_named(visitor, "Billing::Invoice")
      support = type_named(visitor, "Billing::Support")

      expect(billing).to have_attributes(kind: :module, namespace: "")
      expect(invoice).to have_attributes(kind: :class, namespace: "Billing")
      expect(support).to have_attributes(kind: :module, namespace: "Billing")
    end

    it "marks container-only modules as namespace-only" do
      visitor = visit(<<~RUBY)
        module Billing
          class Invoice
          end
        end
      RUBY

      expect(type_named(visitor, "Billing")).to be_namespace_only
      expect(type_named(visitor, "Billing::Invoice")).not_to be_namespace_only
    end

    it "does not mark modules with their own methods as namespace-only" do
      visitor = visit(<<~RUBY)
        module Billing
          def self.configure
            nil
          end

          class Invoice
          end
        end
      RUBY

      expect(type_named(visitor, "Billing")).not_to be_namespace_only
    end

    it "treats module Foo::Bar as the full declaration name" do
      visitor = visit(<<~RUBY)
        module Foo::Bar
          class Baz
          end
        end
      RUBY

      expect(type_named(visitor, "Foo::Bar")).to have_attributes(kind: :module, namespace: "Foo")
      expect(type_named(visitor, "Foo::Bar::Baz")).to have_attributes(namespace: "Foo::Bar")
    end

    it "creates a named class for Struct.new assignments" do
      visitor = visit("Point = Struct.new(:x, :y)\n")

      point = type_named(visitor, "Point")

      expect(point).to have_attributes(kind: :class, namespace: "")
      expect(point).not_to be_abstract
    end

    it "creates a named class for Class.new assignments and extracts its methods" do
      visitor = visit(<<~RUBY)
        module Builders
          Widget = Class.new do
            def build
              "widget"
            end

            def self.default
              new
            end
          end
        end
      RUBY

      widget = type_named(visitor, "Builders::Widget")
      method_names = visitor.methods
                            .select { |m| m.owner_qualified_name == "Builders::Widget" }
                            .map(&:name)

      expect(widget).to have_attributes(kind: :class, namespace: "Builders")
      expect(method_names).to contain_exactly("build", "default")
    end

    it "creates an anonymous type with a synthetic id for unassigned Class.new" do
      visitor = visit(<<~RUBY)
        module Registry
          SomeRegistry.register(Class.new do
            def call
              nil
            end
          end)
        end
      RUBY

      anonymous = visitor.types.find(&:anonymous?)

      expect(anonymous).to have_attributes(kind: :class, namespace: "Registry")
      expect(anonymous.synthetic_id).to eq("lib/example.rb:2:0")
      expect(anonymous.concrete_public_instance_methods).to eq(1)
    end

    it "emits one definition per reopening in the same source" do
      visitor = visit(<<~RUBY)
        class Invoice
        end

        class Invoice
          def total
            0
          end
        end
      RUBY

      expect(visitor.types.count { |type| type.qualified_name == "Invoice" }).to eq(2)
    end

    it "ignores dynamic constant paths without crashing" do
      visitor = visit(<<~RUBY)
        class (Module.new)::Dynamic
          def call
            Thing
          end
        end

        object::Const
      RUBY

      expect(visitor.types).to be_empty
      expect(visitor.references.map(&:raw_name)).to include("Thing")
    end
  end

  describe "method definitions" do
    it "extracts instance and class methods for the owning type" do
      visitor = visit(<<~RUBY)
        class Calculator
          def call
            42
          end

          def self.build
            new
          end

          class << self
            def default
              new
            end
          end
        end
      RUBY

      methods = visitor.methods.to_h { |method| [method.name, method] }

      expect(methods["call"]).to have_attributes(kind: :instance,
                                                 owner_qualified_name: "Calculator")
      expect(methods["build"]).to have_attributes(kind: :class)
      expect(methods["default"]).to have_attributes(kind: :class)
    end

    it "applies bare visibility changes to following methods" do
      visitor = visit(<<~RUBY)
        class Invoice
          def total
            0
          end

          private

          def secret
            "hidden"
          end
        end
      RUBY

      methods = visitor.methods.to_h { |method| [method.name, method] }

      expect(methods["total"].visibility).to eq(:public)
      expect(methods["secret"].visibility).to eq(:private)
    end

    it "applies visibility to methods listed as symbols" do
      visitor = visit(<<~RUBY)
        class Invoice
          def total
            0
          end

          private :total
        end
      RUBY

      expect(visitor.methods.first.visibility).to eq(:private)
    end

    it "counts attr helpers as concrete public methods" do
      visitor = visit(<<~RUBY)
        class Invoice
          attr_reader :total, :currency
          attr_accessor :status
        end
      RUBY

      invoice = type_named(visitor, "Invoice")

      expect(invoice.concrete_public_instance_methods).to eq(3)
      expect(invoice).not_to be_abstract
    end

    it "supports inline private def" do
      visitor = visit(<<~RUBY)
        class Invoice
          private def secret
            1
          end
        end
      RUBY

      expect(visitor.methods.first).to have_attributes(name: "secret", visibility: :private)
    end

    it "traverses non-symbol visibility arguments" do
      visitor = visit(<<~RUBY)
        class Invoice
          private(*NAMES)
        end
      RUBY

      expect(visitor.references.map(&:raw_name)).to include("NAMES")
    end
  end

  describe "abstractness rules" do
    it "marks a class with an abstract instance method and no concrete public method as abstract" do
      visitor = visit(<<~RUBY)
        class Shape
          def area
            raise NotImplementedError
          end
        end
      RUBY

      expect(type_named(visitor, "Shape")).to be_abstract
    end

    it "keeps a class concrete when it also declares a concrete public method" do
      visitor = visit(<<~RUBY)
        class Shape
          def area
            raise NotImplementedError
          end

          def name
            "shape"
          end
        end
      RUBY

      shape = type_named(visitor, "Shape")

      expect(shape).not_to be_abstract
      expect(shape.concrete_public_instance_methods).to eq(1)
    end

    it "keeps a class abstract when its only concrete methods are private" do
      visitor = visit(<<~RUBY)
        class Shape
          def area
            raise NotImplementedError
          end

          private

          def helper
            42
          end
        end
      RUBY

      shape = type_named(visitor, "Shape")

      expect(shape).to be_abstract
      expect(shape.concrete_public_instance_methods).to eq(0)
    end

    it "treats service objects with only class methods as concrete" do
      visitor = visit(<<~RUBY)
        class ChargeCustomer
          def self.call
            42
          end
        end
      RUBY

      expect(type_named(visitor, "ChargeCustomer")).not_to be_abstract
    end
  end

  describe "constant references" do
    it "records the raw name, lexical nesting, and source namespace" do
      visitor = visit(<<~RUBY)
        module Shop
          module Billing
            class Invoice
              def total
                Core::Registry.new
              end
            end
          end
        end
      RUBY

      reference = visitor.references.first

      expect(reference).to have_attributes(
        raw_name: "Core::Registry",
        absolute: false,
        lexical_nesting: ["Shop::Billing::Invoice", "Shop::Billing", "Shop"],
        source_namespace: "Shop::Billing"
      )
    end

    it "records absolute references without the leading colons" do
      visitor = visit("::Core::Registry.new\n")

      reference = visitor.references.first

      expect(reference).to have_attributes(raw_name: "Core::Registry", absolute: true)
    end

    it "records a constant path once, not each segment" do
      visitor = visit("A::B::C.new\n")

      expect(visitor.references.map(&:raw_name)).to eq(["A::B::C"])
    end

    it "records superclass and mixin references but not the declared constant" do
      visitor = visit(<<~RUBY)
        class Foo::Bar < Base
          include Mixin
        end
      RUBY

      expect(visitor.references.map(&:raw_name)).to contain_exactly("Base", "Mixin")
    end

    it "does not treat assignment targets as references" do
      visitor = visit("Value = Source\n")

      expect(visitor.references.map(&:raw_name)).to eq(["Source"])
    end

    it "records references from constant path assignments" do
      visitor = visit("Foo::Bar = Source\n")

      expect(visitor.references.map(&:raw_name)).to eq(["Source"])
    end

    it "creates a named type from a constant path Class.new assignment" do
      visitor = visit(<<~RUBY)
        Builders::Widget = Class.new do
          def build
            "widget"
          end
        end
      RUBY

      expect(type_named(visitor, "Builders::Widget")).to have_attributes(kind: :class)
    end

    it "collects references from top-level methods without a type" do
      visitor = visit(<<~RUBY)
        def helper
          TopLevel::Thing
        end
      RUBY

      expect(visitor.references.map(&:raw_name)).to eq(["TopLevel::Thing"])
    end

    it "records references inside method bodies" do
      visitor = visit(<<~RUBY)
        class Invoice
          def total
            Calculator.call
          end
        end
      RUBY

      expect(visitor.references.map(&:raw_name)).to include("Calculator")
    end
  end

  describe "load directives" do
    it "records require, require_relative, and require_all literals" do
      visitor = visit(<<~RUBY)
        require "json"
        require_relative "core"
        require_all "app"
      RUBY

      directives = visitor.load_directives

      expect(directives.map(&:kind)).to eq(%i[require require_relative require_all])
      expect(directives.map(&:raw_path)).to eq(%w[json core app])
      expect(directives.map(&:resolution)).to eq(%i[unresolved unresolved unresolved])
    end

    it "marks a dynamic require as dynamic" do
      visitor = visit("require ENV.fetch(\"LIB\")\n")

      expect(visitor.load_directives.first).to have_attributes(raw_path: nil, resolution: :dynamic)
    end

    it "marks an interpolated require path as dynamic" do
      visitor = visit("require \"features/\#{name}\"\n")

      expect(visitor.load_directives.first).to have_attributes(raw_path: nil, resolution: :dynamic)
    end
  end
end
