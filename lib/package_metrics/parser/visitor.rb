# frozen_string_literal: true

require "prism"

require "package_metrics/parser/type_definition"
require "package_metrics/parser/method_definition"
require "package_metrics/parser/reference"
require "package_metrics/parser/load_directive"

module PackageMetrics
  module Parser
    # Prism visitor that extracts type definitions, method definitions, constant
    # references, and load directives from a single source file.
    #
    # It keeps a stack of declaration frames so nested types receive their full
    # qualified name and references keep the lexical nesting needed to resolve
    # them later, without retaining the AST.
    class Visitor < Prism::Visitor
      LOAD_DIRECTIVES = {
        require: :require,
        require_relative: :require_relative,
        require_all: :require_all
      }.freeze
      ATTRIBUTE_METHODS = %i[attr_reader attr_writer attr_accessor].freeze
      VISIBILITY_METHODS = %i[private protected public].freeze
      CLASS_FACTORY_NAME = :new
      CLASS_FACTORY_CONSTANTS = %w[Class Struct].freeze

      attr_reader :types, :methods, :references, :load_directives

      def initialize(relative_path:)
        super()
        @relative_path = relative_path
        @types = []
        @methods = []
        @references = []
        @load_directives = []
        @frames = []
        @anonymous_counter = 0
        @forced_visibility = nil
      end

      def visit_module_node(node)
        visit_type_node(node, :module)
      end

      def visit_class_node(node)
        visit_type_node(node, :class)
      end

      def visit_singleton_class_node(node)
        frame = @frames.last
        return super unless frame

        singleton = push_frame(
          fqn: frame[:fqn], synthetic_id: frame[:synthetic_id], kind: frame[:kind],
          namespace: frame[:namespace], line: node.location.start_line,
          nesting: false, singleton: true, owner_fqn: owner_name(frame),
          methods: frame[:methods]
        )
        node.body&.accept(self)
        @frames.pop
        singleton
      end

      def visit_def_node(node)
        frame = @frames.last

        unless frame
          visit_method_parts(node)
          return
        end

        definition = build_method(node, frame)
        frame[:methods] << definition
        @methods << definition
        visit_method_parts(node)
      end

      def visit_call_node(node)
        if visibility_call?(node)
          handle_visibility(node, node.name)
        elsif load_call?(node)
          record_load(node, LOAD_DIRECTIVES.fetch(node.name))
        elsif attribute_call?(node)
          record_attributes(node)
        elsif class_factory?(node) && node.block
          record_anonymous_type(node)
        else
          super
        end
      end

      def visit_constant_write_node(node)
        if class_factory?(node.value)
          namespace = current_declaration_namespace
          define_factory_type(node.value, join(namespace, node.name.to_s), namespace)
        else
          node.value&.accept(self)
        end
      end

      def visit_constant_path_write_node(node)
        target_name = constant_full_name(node.target)

        if class_factory?(node.value) && target_name
          define_factory_type(node.value, target_name, namespace_of(target_name))
        else
          node.value&.accept(self)
        end
      end

      def visit_constant_read_node(node)
        record_reference(node.name.to_s, absolute: false, line: node.location.start_line)
      end

      def visit_constant_path_node(node)
        full_name = constant_full_name(node)
        return super if full_name.nil?

        record_reference(
          full_name.delete_prefix("::"),
          absolute: full_name.start_with?("::"),
          line: node.location.start_line
        )
      end

      private

      def visit_type_node(node, kind)
        node.superclass&.accept(self) if node.is_a?(Prism::ClassNode)
        declaration = declaration_for(node.constant_path)

        unless declaration
          node.body&.accept(self)
          return
        end

        fqn, namespace = declaration
        count_nested_type(namespace)
        frame = push_frame(
          fqn: fqn, synthetic_id: nil, kind: kind, namespace: namespace,
          line: node.location.start_line, nesting: true
        )
        node.body&.accept(self)
        @frames.pop
        @types << build_type(frame)
      end

      def declaration_for(constant_path)
        case constant_path
        when Prism::ConstantReadNode
          namespace = current_declaration_namespace
          [join(namespace, constant_path.name.to_s), namespace]
        when Prism::ConstantPathNode
          full_name = constant_full_name(constant_path)
          return nil if full_name.nil?

          fqn = full_name.delete_prefix("::")
          [fqn, namespace_of(fqn)]
        end
      end

      def define_factory_type(call_node, fqn, namespace)
        count_nested_type(namespace)
        frame = push_frame(
          fqn: fqn, synthetic_id: nil, kind: :class, namespace: namespace,
          line: call_node.location.start_line, nesting: true
        )
        call_node.arguments&.accept(self)
        call_node.block&.body&.accept(self)
        @frames.pop
        @types << build_type(frame)
      end

      def record_anonymous_type(call_node)
        line = call_node.location.start_line
        namespace = current_declaration_namespace
        count_nested_type(namespace)
        frame = push_frame(
          fqn: nil, synthetic_id: next_synthetic_id(line), kind: :class,
          namespace: namespace, line: line, nesting: false
        )
        call_node.arguments&.accept(self)
        call_node.block&.body&.accept(self)
        @frames.pop
        @types << build_type(frame)
      end

      def build_type(frame)
        abstract_methods, concrete_public = method_counts(frame)

        TypeDefinition.new(
          qualified_name: frame[:fqn],
          synthetic_id: frame[:synthetic_id] || default_synthetic_id(frame),
          kind: frame[:kind],
          namespace: frame[:namespace],
          file_path: @relative_path,
          line: frame[:line],
          abstract: frame[:kind] == :module ||
            (abstract_methods.positive? && concrete_public.zero?),
          abstract_instance_methods: abstract_methods,
          concrete_public_instance_methods: concrete_public,
          namespace_only: namespace_only?(frame)
        )
      end

      def method_counts(frame)
        instance_methods = frame[:methods].select { |method| method.kind == :instance }
        concrete_public = instance_methods.count do |method|
          !method.abstract? && method.visibility == :public
        end

        [instance_methods.count(&:abstract?), concrete_public]
      end

      def namespace_only?(frame)
        frame[:kind] == :module && frame[:methods].empty? && frame[:nested_type_count].positive?
      end

      def build_method(node, frame)
        MethodDefinition.new(
          name: node.name.to_s,
          kind: method_kind(node, frame),
          visibility: @forced_visibility || frame[:visibility],
          abstract: MethodDefinition.abstract_body?(node.body),
          owner_qualified_name: owner_name(frame),
          file_path: @relative_path,
          line: node.location.start_line
        )
      end

      def method_kind(node, frame)
        return :class if node.receiver

        frame[:singleton] ? :class : :instance
      end

      def visit_method_parts(node)
        node.parameters&.accept(self)
        node.body&.accept(self)
      end

      def visibility_call?(node)
        VISIBILITY_METHODS.include?(node.name) && node.receiver.nil?
      end

      def load_call?(node)
        LOAD_DIRECTIVES.key?(node.name) && node.receiver.nil?
      end

      def attribute_call?(node)
        ATTRIBUTE_METHODS.include?(node.name) && node.receiver.nil?
      end

      def class_factory?(node)
        return false unless node.is_a?(Prism::CallNode) && node.name == CLASS_FACTORY_NAME

        CLASS_FACTORY_CONSTANTS.include?(constant_name(node.receiver))
      end

      def constant_name(node)
        case node
        when Prism::ConstantReadNode
          node.name.to_s
        when Prism::ConstantPathNode
          constant_full_name(node)&.delete_prefix("::")
        end
      end

      # Dynamic constant paths (e.g. `object::Const`) cannot produce a name;
      # Prism raises instead of returning nil, so they are treated as ignored.
      def constant_full_name(node)
        node.full_name
      rescue Prism::ConstantPathNode::DynamicPartsInConstantPathError
        nil
      end

      def handle_visibility(node, visibility)
        frame = @frames.last
        arguments = node.arguments&.arguments || []

        if arguments.empty?
          frame[:visibility] = visibility if frame
          return
        end

        arguments.each do |argument|
          apply_visibility_argument(argument, visibility)
        end
      end

      def apply_visibility_argument(argument, visibility)
        case argument
        when Prism::DefNode
          with_forced_visibility(visibility) { argument.accept(self) }
        when Prism::SymbolNode
          apply_visibility_to_methods(argument.unescaped, visibility)
        else
          argument.accept(self)
        end
      end

      def with_forced_visibility(visibility)
        previous = @forced_visibility
        @forced_visibility = visibility
        yield
      ensure
        @forced_visibility = previous
      end

      def apply_visibility_to_methods(name, visibility)
        frame = @frames.last
        return unless frame

        owner = owner_name(frame)
        replacements = {}
        @methods.each do |method|
          next unless method.owner_qualified_name == owner && method.name == name

          replacements[method] = copy_method(method, visibility)
        end

        replace_methods(@methods, replacements)
        replace_methods(frame[:methods], replacements)
      end

      def copy_method(method, visibility)
        MethodDefinition.new(
          name: method.name,
          kind: method.kind,
          visibility: visibility,
          abstract: method.abstract?,
          owner_qualified_name: method.owner_qualified_name,
          file_path: method.file_path,
          line: method.line
        )
      end

      def replace_methods(methods, replacements)
        methods.map! { |method| replacements.fetch(method, method) }
      end

      def record_attributes(node)
        frame = @frames.last
        return unless frame

        (node.arguments&.arguments || []).each do |argument|
          next unless argument.is_a?(Prism::SymbolNode)

          add_attribute_method(argument.unescaped, frame, node.location.start_line)
        end
      end

      def add_attribute_method(name, frame, line)
        definition = MethodDefinition.new(
          name: name,
          kind: frame[:singleton] ? :class : :instance,
          visibility: frame[:visibility],
          abstract: false,
          owner_qualified_name: owner_name(frame),
          file_path: @relative_path,
          line: line
        )
        frame[:methods] << definition
        @methods << definition
      end

      def record_load(node, kind)
        argument = node.arguments&.arguments&.first
        raw_path = argument.is_a?(Prism::StringNode) ? argument.unescaped : nil

        @load_directives << LoadDirective.new(
          kind: kind,
          raw_path: raw_path,
          resolution: raw_path ? :unresolved : :dynamic,
          file_path: @relative_path,
          line: node.location.start_line
        )

        argument.accept(self) if raw_path.nil? && argument
      end

      def record_reference(raw_name, absolute:, line:)
        @references << Reference.new(
          raw_name: raw_name,
          absolute: absolute,
          lexical_nesting: current_lexical_nesting,
          source_namespace: current_source_namespace,
          file_path: @relative_path,
          line: line
        )
      end

      def push_frame(fqn:, synthetic_id:, kind:, namespace:, line:, nesting:,
                     singleton: false, owner_fqn: nil, methods: nil)
        frame = {
          fqn: fqn,
          synthetic_id: synthetic_id,
          kind: kind,
          namespace: namespace,
          line: line,
          nesting: nesting,
          singleton: singleton,
          owner_fqn: owner_fqn,
          visibility: :public,
          methods: methods || [],
          nested_type_count: 0
        }
        @frames << frame
        frame
      end

      def count_nested_type(namespace)
        parent = @frames.last
        parent[:nested_type_count] += 1 if parent && parent[:fqn] == namespace
      end

      def current_declaration_namespace
        current_type_frame&.fetch(:fqn) || ""
      end

      def current_source_namespace
        current_type_frame&.fetch(:namespace) || ""
      end

      def current_type_frame
        @frames.reverse.find { |frame| frame[:nesting] && frame[:fqn] }
      end

      def current_lexical_nesting
        @frames.select { |frame| frame[:nesting] && frame[:fqn] }
               .map { |frame| frame[:fqn] }
               .reverse
      end

      def owner_name(frame)
        frame[:owner_fqn] || frame[:fqn] || frame[:synthetic_id]
      end

      def join(namespace, name)
        namespace.empty? ? name : "#{namespace}::#{name}"
      end

      def namespace_of(qualified_name)
        parts = qualified_name.split("::")
        parts[0..-2].join("::")
      end

      def default_synthetic_id(frame)
        "#{@relative_path}:#{frame[:line]}:#{frame[:fqn]}"
      end

      def next_synthetic_id(line)
        id = "#{@relative_path}:#{line}:#{@anonymous_counter}"
        @anonymous_counter += 1
        id
      end
    end
  end
end
