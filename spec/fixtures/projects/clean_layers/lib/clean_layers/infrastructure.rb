# frozen_string_literal: true

require_relative "domain"

# Package: CleanLayers::Infrastructure
# Depends on CleanLayers::Domain.
module CleanLayers
  module Infrastructure
    class OrderRepository
      def initialize(order = CleanLayers::Domain::Order.new)
        @order = order
      end
    end
  end
end
