# frozen_string_literal: true

# Package: CleanLayers::Domain
# Types: Order (concrete), Validator (abstract module) -> A = 0.5
module CleanLayers
  module Domain
    class Order
      def total
        0
      end
    end

    module Validator
      def validate(_order)
        raise NotImplementedError
      end
    end
  end
end
