# frozen_string_literal: true

require "target"

# Two files end with /target.rb, so the suffix match is ambiguous: no edge.
module Loads
  module AmbiguousUserPackage
    class Entry
    end
  end
end
