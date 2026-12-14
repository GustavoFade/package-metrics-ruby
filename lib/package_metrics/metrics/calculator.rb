# frozen_string_literal: true

module PackageMetrics
  module Metrics
    # Common contract for metric calculators: a class responding to `.call`.
    module Calculator
      def self.included(base)
        base.extend(ClassMethods)
      end

      module ClassMethods
        def call(*)
          raise NotImplementedError, "#{name} must implement .call"
        end
      end
    end
  end
end
