# frozen_string_literal: true

module Cycle
  module Beta
    class Entry
      def peer
        Cycle::Alpha::Entry.new
      end
    end
  end
end
