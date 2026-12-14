# frozen_string_literal: true

require_relative "domain"

# Package: CleanLayers::Application
# Depends on CleanLayers::Domain through a constant and the load directive.
module CleanLayers
  module Application
    class PlaceOrder
      def initialize(validator = CleanLayers::Domain::Validator)
        @validator = validator
      end

      def call
        CleanLayers::Domain::Order.new
      end
    end
  end
end
