# frozen_string_literal: true

module PackageMetrics
  module Parser
    # A class or module declared in the analyzed source code.
    #
    # Named types are identified by their qualified name so reopenings across
    # files can be merged by the TypeRegistry. Anonymous types are identified
    # by a stable synthetic id derived from their location.
    class TypeDefinition
      attr_reader :qualified_name, :synthetic_id, :kind, :namespace, :file_path, :line,
                  :abstract_instance_methods, :concrete_public_instance_methods

      def initialize(
        qualified_name:, synthetic_id:, kind:, namespace:, file_path:, line:,
        abstract: false, abstract_instance_methods: 0,
        concrete_public_instance_methods: 0, namespace_only: false
      )
        @qualified_name = qualified_name
        @synthetic_id = synthetic_id
        @kind = kind
        @namespace = namespace
        @file_path = file_path
        @line = line
        @abstract = abstract
        @abstract_instance_methods = abstract_instance_methods
        @concrete_public_instance_methods = concrete_public_instance_methods
        @namespace_only = namespace_only
        freeze
      end

      def anonymous?
        @qualified_name.nil?
      end

      def module?
        @kind == :module
      end

      def abstract?
        @abstract
      end

      # A module that only contains other declarations acts as a namespace and
      # is not counted as a type of its parent package.
      def namespace_only?
        @namespace_only
      end

      def counts_as_type?
        !@namespace_only
      end

      def merge(other)
        raise ArgumentError, "cannot merge different type identities" unless same_identity?(other)

        abstract_methods = @abstract_instance_methods + other.abstract_instance_methods
        concrete_methods = @concrete_public_instance_methods +
                           other.concrete_public_instance_methods

        self.class.new(
          qualified_name: @qualified_name,
          synthetic_id: @synthetic_id,
          kind: @kind,
          namespace: @namespace,
          file_path: @file_path,
          line: @line,
          abstract: module? || (abstract_methods.positive? && concrete_methods.zero?),
          abstract_instance_methods: abstract_methods,
          concrete_public_instance_methods: concrete_methods,
          namespace_only: @namespace_only && other.namespace_only?
        )
      end

      def ==(other)
        other.is_a?(self.class) && same_identity?(other)
      end
      alias eql? ==

      def hash
        identity.hash
      end

      def inspect
        "#<#{self.class.name} #{@qualified_name || @synthetic_id} #{@kind}>"
      end

      protected

      def same_identity?(other)
        identity == other.send(:identity)
      end

      def identity
        anonymous? ? [:anonymous, @synthetic_id] : [:named, @qualified_name]
      end
    end
  end
end
