# frozen_string_literal: true

module GodPackage
  module FeatureB
    class Worker
      def registry
        GodPackage::Hub::Registry.new
      end
    end
  end
end
