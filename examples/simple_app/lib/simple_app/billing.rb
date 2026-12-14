# frozen_string_literal: true

require_relative "core"

module SimpleApp
  module Billing
    class Invoice
      def initialize(registry)
        @registry = registry
      end

      def total
        @registry.fetch(:total)
      end
    end

    class Ledger
      def initialize
        @registry = SimpleApp::Core::Registry.new
      end

      def record(amount)
        @registry.register(:total, amount)
      end
    end
  end
end
