# frozen_string_literal: true

# Package: Abstractness (4 types, 2 abstract -> A = 0.5)
module Abstractness
  # Abstract module (mixins count as abstract types).
  module Greeting
    def greet
      raise NotImplementedError
    end
  end

  # Abstract class: one abstract instance method, no concrete public method.
  class Shape
    def area
      raise NotImplementedError, "subclasses must implement area"
    end
  end

  # Concrete subclass.
  class Circle < Shape
    def area
      3.14
    end
  end

  # Service object with only class methods: concrete.
  class Calculator
    def self.call
      42
    end
  end
end
