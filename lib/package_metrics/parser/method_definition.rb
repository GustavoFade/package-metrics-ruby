# frozen_string_literal: true

require "prism"

module PackageMetrics
  module Parser
    # A method declared by a type in the analyzed source code.
    class MethodDefinition
      KINDS = %i[instance class].freeze
      VISIBILITIES = %i[public private protected].freeze

      attr_reader :name, :kind, :visibility, :owner_qualified_name, :file_path, :line

      def initialize(
        name:, kind:, owner_qualified_name:, file_path:, line:,
        visibility: :public, abstract: false
      )
        @name = name
        @kind = kind
        @visibility = visibility
        @abstract = abstract
        @owner_qualified_name = owner_qualified_name
        @file_path = file_path
        @line = line
        freeze
      end

      def abstract?
        @abstract
      end

      # A body is abstract when every statement is a `raise`/`fail` of
      # NotImplementedError (including `NotImplementedError.new`).
      def self.abstract_body?(body)
        statements = normalize(body)
        return false if statements.empty?

        statements.all? { |statement| not_implemented_raise?(statement) }
      end

      def self.not_implemented_raise?(node)
        return false unless node.is_a?(Prism::CallNode)
        return false unless %i[raise fail].include?(node.name)

        not_implemented_constant?(node.arguments&.arguments&.first)
      end
      private_class_method :not_implemented_raise?

      def self.not_implemented_constant?(node)
        case node
        when Prism::ConstantReadNode
          node.name == :NotImplementedError
        when Prism::ConstantPathNode
          ["::NotImplementedError", "NotImplementedError"].include?(node.full_name)
        when Prism::CallNode
          node.name == :new && not_implemented_constant?(node.receiver)
        else
          false
        end
      end
      private_class_method :not_implemented_constant?

      def self.normalize(body)
        case body
        when nil then []
        when Prism::StatementsNode then body.body
        when Array then body.compact
        else [body]
        end
      end
      private_class_method :normalize
    end
  end
end
