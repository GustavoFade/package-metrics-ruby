# frozen_string_literal: true

require_relative "billing"
require_relative "customers"

module SimpleApp
  module Web
    class Checkout
      def initialize
        @invoice = SimpleApp::Billing::Invoice.new(nil)
        @customer = SimpleApp::Customers::Customer.new(nil)
      end

      def call
        [@invoice, @customer]
      end
    end

    class Dashboard
      def render
        "dashboard"
      end
    end
  end
end
