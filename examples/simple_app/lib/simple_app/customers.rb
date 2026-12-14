# frozen_string_literal: true

require_relative "core"

module SimpleApp
  module Customers
    class Customer
      def initialize(registry)
        @registry = registry
      end

      def name
        @registry.fetch(:name)
      end
    end

    class Finder
      def initialize
        @registry = SimpleApp::Core::Registry.new
      end

      def find(key)
        @registry.fetch(key)
      end
    end
  end
end
