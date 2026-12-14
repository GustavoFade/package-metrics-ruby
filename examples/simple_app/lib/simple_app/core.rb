# frozen_string_literal: true

module SimpleApp
  module Core
    # Abstract interface implemented by concrete repositories.
    module Repository
      def find(_id)
        raise NotImplementedError
      end
    end

    # Concrete in-memory registry used by the other packages.
    class Registry
      def initialize
        @entries = {}
      end

      def register(key, value)
        @entries[key] = value
      end

      def fetch(key)
        @entries.fetch(key)
      end
    end
  end
end
