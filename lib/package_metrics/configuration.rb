# frozen_string_literal: true

require "yaml"

module PackageMetrics
  # Effective analysis configuration, merged from defaults, a YAML file, and
  # programmatic/CLI overrides with `CLI > file > defaults` precedence.
  class Configuration
    DEFAULT_FILE = ".package_metrics.yml"
    GROUPINGS = %i[namespace file class].freeze
    THRESHOLD_KEYS = %i[distance afferent efferent].freeze
    REPORT_KEYS = %w[title output].freeze
    FILE_KEYS = %w[paths exclude excludes grouping thresholds report fail_above_distance].freeze
    HASH_KEYS = %w[grouping exclude excludes thresholds fail_above_distance].freeze

    attr_reader :paths, :excludes, :grouping, :thresholds, :fail_above_distance,
                :warnings, :config_path, :report_title, :report_output

    def self.default
      new
    end

    # Loads the effective configuration file: an explicit path when given,
    # otherwise `.package_metrics.yml` in the working directory when present,
    # otherwise the defaults.
    #
    # @param path [String, nil] explicit configuration file
    # @param working_directory [String] root for the default file discovery
    # @return [Configuration]
    # @raise [ConfigurationError] when the explicit file is missing or invalid
    # @since 0.3.0
    def self.load(path: nil, working_directory: Dir.pwd)
      candidate = path || default_file_in(working_directory)
      return default if candidate.nil?

      load_file(candidate)
    end

    def self.default_file_in(working_directory)
      candidate = File.join(working_directory.to_s, DEFAULT_FILE)
      candidate if File.exist?(candidate)
    end
    private_class_method :default_file_in

    def self.load_file(path)
      raise ConfigurationError, "configuration file not found: #{path}" unless File.exist?(path)

      data = YAML.safe_load_file(path, permitted_classes: [], aliases: false)
      data = {} if data.nil?
      raise ConfigurationError, "invalid configuration: expected a mapping" unless data.is_a?(Hash)

      from_mapping(data, FILE_KEYS, config_path: path, strict: false)
    rescue Psych::Exception => e
      raise ConfigurationError, "invalid configuration: #{e.message}"
    end

    def self.from_hash(hash)
      raise ConfigurationError, "invalid configuration: expected a mapping" unless hash.is_a?(Hash)

      from_mapping(hash, HASH_KEYS, strict: true)
    end

    # Builds the effective configuration for the public API: the provided paths
    # replace the configured ones, and the result must have at least one path.
    def self.resolve(paths, config)
      base = base_for(config)
      merged = base.with_overrides(paths: Array(paths))
      merged.validate_paths!
    end

    def self.base_for(config)
      case config
      when nil then default
      when Configuration then config
      when Hash then from_hash(config)
      else raise ConfigurationError, "config must be a Hash or PackageMetrics::Configuration"
      end
    end
    private_class_method :base_for

    def self.from_mapping(data, allowed_keys, config_path: nil, strict: false)
      normalized = data.transform_keys(&:to_s)
      unknown = normalized.keys - allowed_keys
      raise_unknown!(unknown) if strict && unknown.any?

      new(**mapping_attributes(normalized, unknown: unknown, config_path: config_path))
    end
    private_class_method :from_mapping

    def self.mapping_attributes(normalized, unknown:, config_path:)
      report = report_values(normalized["report"])
      {
        paths: Array(normalized["paths"]),
        excludes: Array(normalized["exclude"] || normalized["excludes"]),
        grouping: normalized["grouping"] || :namespace,
        thresholds: normalized["thresholds"] || {},
        fail_above_distance: normalized["fail_above_distance"],
        report_title: report[:title],
        report_output: report[:output],
        warnings: unknown.map { |key| "unknown configuration key: #{key}" } + report[:warnings],
        config_path: config_path
      }
    end
    private_class_method :mapping_attributes

    def self.report_values(raw)
      return { title: nil, output: nil, warnings: [] } if raw.nil?
      unless raw.is_a?(Hash)
        raise ConfigurationError, "invalid configuration: report must be a mapping"
      end

      data = raw.transform_keys(&:to_s)
      {
        title: data["title"],
        output: data["output"],
        warnings: (data.keys - REPORT_KEYS).map do |key|
          "unknown report configuration key: #{key}"
        end
      }
    end
    private_class_method :report_values

    def self.raise_unknown!(unknown)
      raise ConfigurationError, "unknown configuration key: #{unknown.first}"
    end
    private_class_method :raise_unknown!

    def initialize(
      paths: [], excludes: [], grouping: :namespace, thresholds: {},
      fail_above_distance: nil, report_title: nil, report_output: nil,
      warnings: [], config_path: nil
    )
      @paths = Array(paths).map(&:to_s).freeze
      @excludes = Array(excludes).flatten.map(&:to_s).freeze
      @grouping = normalize_grouping(grouping)
      @thresholds = normalize_thresholds(thresholds).freeze
      @fail_above_distance = normalize_distance(fail_above_distance, "fail_above_distance")
      @report_title = normalize_report_value(report_title, "report title")
      @report_output = normalize_report_value(report_output, "report output")
      @warnings = Array(warnings).freeze
      @config_path = config_path
      validate_path_entries!
      freeze
    end

    def with_overrides(overrides = {})
      self.class.new(**merged_attributes(normalize_overrides(overrides)))
    end

    def merged_attributes(overrides)
      {
        paths: replacement_paths(overrides),
        excludes: excludes + Array(overrides[:excludes]),
        grouping: overrides[:grouping] || grouping,
        thresholds: thresholds.merge(present_thresholds(overrides[:thresholds])),
        fail_above_distance: fail_above_distance_override(overrides),
        report_title: report_title,
        report_output: report_output,
        warnings: warnings,
        config_path: config_path
      }
    end

    def validate_paths!
      raise ConfigurationError, "paths cannot be empty" if @paths.empty?

      self
    end

    private

    def normalize_overrides(overrides)
      return {} unless overrides.is_a?(Hash)

      overrides.transform_keys(&:to_sym)
    end

    def replacement_paths(overrides)
      replacement = Array(overrides[:paths]).map(&:to_s)
      replacement.empty? ? paths : replacement
    end

    def present_thresholds(raw)
      return {} unless raw.is_a?(Hash)

      raw.transform_keys(&:to_sym).compact
    end

    def fail_above_distance_override(overrides)
      return fail_above_distance unless overrides.key?(:fail_above_distance)

      overrides[:fail_above_distance]
    end

    def normalize_grouping(value)
      grouping = value.to_s.to_sym
      raise ConfigurationError, "unknown grouping: #{value}" unless GROUPINGS.include?(grouping)

      grouping
    end

    def normalize_thresholds(raw)
      raise ConfigurationError, "thresholds must be a mapping" unless raw.is_a?(Hash)

      data = raw.transform_keys(&:to_s)
      THRESHOLD_KEYS.to_h { |key| [key, normalize_threshold(key, data[key.to_s])] }
    end

    def normalize_threshold(key, value)
      return nil if value.nil?
      return normalize_distance(value, "distance") if key == :distance

      normalize_coupling(value, key.to_s)
    end

    def normalize_distance(value, name)
      return nil if value.nil?

      distance = Float(value)
      unless distance.between?(0.0, 1.0)
        raise ConfigurationError, "#{name} threshold must be between 0.0 and 1.0"
      end

      distance
    rescue ArgumentError, TypeError
      raise ConfigurationError, "#{name} threshold must be a number between 0.0 and 1.0"
    end

    def normalize_coupling(value, name)
      unless value.is_a?(Integer) && !value.negative?
        raise ConfigurationError, "#{name} threshold must be a non-negative integer"
      end

      value
    end

    def normalize_report_value(value, name)
      return nil if value.nil?

      text = value.is_a?(String) ? value.strip : ""
      raise ConfigurationError, "#{name} cannot be empty" if text.empty?

      text
    end

    def validate_path_entries!
      @paths.each do |path|
        raise ConfigurationError, "paths cannot contain empty values" if path.strip.empty?
      end
    end
  end
end
