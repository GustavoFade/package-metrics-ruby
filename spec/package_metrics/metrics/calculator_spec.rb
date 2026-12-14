# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Metrics::Calculator do
  it "requires calculators to implement .call" do
    calculator = Class.new { include PackageMetrics::Metrics::Calculator }

    expect { calculator.call }.to raise_error(NotImplementedError, /must implement .call/)
  end
end
