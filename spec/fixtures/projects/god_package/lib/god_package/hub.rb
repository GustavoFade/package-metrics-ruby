# frozen_string_literal: true

# GodPackage::Hub is depended on by FeatureA, FeatureB, and FeatureC:
# Ca = 3, Ce = 0, A = 0.0, I = 0.0, D = 1.0 (zone of pain).
module GodPackage
  module Hub
    class Registry
      def register(name)
        name
      end
    end
  end
end
