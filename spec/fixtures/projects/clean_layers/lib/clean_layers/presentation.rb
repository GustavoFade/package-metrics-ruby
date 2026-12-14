# frozen_string_literal: true

require_relative "application"

# Package: CleanLayers::Presentation
# Depends on CleanLayers::Application.
module CleanLayers
  module Presentation
    class OrdersController
      def initialize(service = CleanLayers::Application::PlaceOrder.new)
        @service = service
      end
    end
  end
end
