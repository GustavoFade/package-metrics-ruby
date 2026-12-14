# frozen_string_literal: true

# JSON and Date are external constants: they must not enter Ca or Ce.
module External
  module Feature
    class Job
      def run
        JSON.generate(payload: Date.today.to_s)
      end
    end
  end
end
