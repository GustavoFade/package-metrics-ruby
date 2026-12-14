# frozen_string_literal: true

module PackageMetrics
  # Base class for every error raised by PackageMetrics.
  class Error < StandardError; end

  # Raised when the configuration is invalid or incomplete.
  class ConfigurationError < Error; end

  # Raised when a required path is missing or nonexistent.
  class PathError < Error; end

  # Raised when the analysis cannot continue.
  class AnalysisError < Error; end
end
