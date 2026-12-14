# frozen_string_literal: true

# Cycle::Alpha <-> Cycle::Beta: each package has Ca = 1 and Ce = 1.
module Cycle
  module Alpha
    class Entry
      def peer
        Cycle::Beta::Entry.new
      end
    end
  end
end
