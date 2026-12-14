# frozen_string_literal: true

module Multi
  module Consumer
    class Uses
      def alpha
        Multi::Shared::Alpha.new
      end
    end
  end
end
