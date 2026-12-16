# frozen_string_literal: true

require "package_metrics/configuration"
require "package_metrics/errors"

module PackageMetrics
  module Mcp
    # Normalized, validated view of a tool call's arguments and the effective
    # configuration built from the CLI's precedence rules.
    class Request
      MODES = %i[analysis export].freeze
      FORMATS = %i[summary json csv html].freeze
      FORMAT_NAMES = FORMATS.join(", ").freeze
      INLINE_OUTPUT = "-"

      # Raised for an invalid argument, carrying the offending parameter when it
      # can be determined.
      class InvalidArgument < ConfigurationError
        attr_reader :parameter

        def initialize(message, parameter: nil)
          super(message)
          @parameter = parameter
        end
      end

      attr_reader :paths, :configuration, :format, :output, :report_title, :working_directory

      # @param arguments [Hash] tool arguments with symbol keys
      # @param working_directory [String] root for relative paths and config
      # @param mode [Symbol] `:analysis` or `:export`
      # @return [Request]
      # @raise [ConfigurationError] when an argument is invalid
      # @since 0.3.0
      def self.from(arguments, working_directory: Dir.pwd, mode: :analysis)
        new(arguments, working_directory: working_directory, mode: mode)
      end

      def initialize(arguments, working_directory: Dir.pwd, mode: :analysis)
        @mode = normalize_mode(mode)
        @working_directory = working_directory.to_s
        options = normalize(arguments)
        @paths = normalize_paths(options[:paths])
        @format = normalize_format(options[:format])
        @output = normalize_output(options[:output])
        @configuration = build_configuration(options)
        @report_title = normalize_report_title(options[:report_title]) ||
                        @configuration.report_title
        freeze
      end

      # @return [Boolean] whether the artifact is returned inline
      # @since 0.3.0
      def inline_output?
        output.nil? || output == INLINE_OUTPUT
      end

      private

      def normalize_mode(mode)
        return mode if MODES.include?(mode)

        raise ConfigurationError, "unsupported request mode: #{mode}"
      end

      def normalize(arguments)
        raise ConfigurationError, "tool arguments must be an object" unless arguments.is_a?(Hash)

        arguments.transform_keys(&:to_sym)
      end

      def normalize_paths(raw)
        paths = Array(raw)
        if paths.empty?
          raise InvalidArgument.new("paths is required and must not be empty", parameter: "paths")
        end

        paths.each do |path|
          next if path.is_a?(String) && !path.strip.empty?

          raise InvalidArgument.new("paths cannot contain empty values", parameter: "paths")
        end
        paths.map(&:strip).freeze
      end

      def normalize_format(raw)
        return nil unless @mode == :export
        raise InvalidArgument.new("format is required for exports", parameter: "format") if raw.nil?

        format = raw.to_s.to_sym
        return format if FORMATS.include?(format)

        raise InvalidArgument.new("format must be one of #{FORMAT_NAMES}", parameter: "format")
      end

      def normalize_output(raw)
        return nil if raw.nil? || raw == INLINE_OUTPUT

        unless raw.is_a?(String) && !raw.strip.empty?
          raise InvalidArgument.new("output cannot be empty", parameter: "output")
        end

        raw.strip.freeze
      end

      def normalize_report_title(raw)
        return nil if raw.nil?

        unless raw.is_a?(String) && !raw.strip.empty?
          raise InvalidArgument.new("report title cannot be empty", parameter: "report_title")
        end

        raw.strip.freeze
      end

      def build_configuration(options)
        base = Configuration.load(path: explicit_config(options[:config]),
                                  working_directory: @working_directory)
        base.with_overrides(overrides(options))
      end

      def explicit_config(raw)
        return nil if raw.nil?

        unless raw.is_a?(String) && !raw.strip.empty?
          raise InvalidArgument.new("config cannot be empty", parameter: "config")
        end

        raw.strip
      end

      def overrides(options)
        result = { paths: paths, excludes: normalize_excludes(options[:exclude]) }
        result[:grouping] = normalize_grouping(options[:grouping]) if options[:grouping]
        thresholds = normalize_thresholds(options)
        result[:thresholds] = thresholds if thresholds.any?
        result[:fail_above_distance] = normalize_fail_above_distance(options) if
          options.key?(:fail_above_distance) && !options[:fail_above_distance].nil?
        result
      end

      def normalize_excludes(raw)
        Array(raw).each do |pattern|
          next if pattern.is_a?(String) && !pattern.strip.empty?

          raise InvalidArgument.new("exclude patterns must be non-empty strings",
                                    parameter: "exclude")
        end
        Array(raw).map(&:strip)
      end

      def normalize_grouping(raw)
        grouping = raw.to_s.to_sym
        return grouping if Configuration::GROUPINGS.include?(grouping)

        raise InvalidArgument.new(
          "grouping must be one of #{Configuration::GROUPINGS.join(', ')}", parameter: "grouping"
        )
      end

      def normalize_thresholds(options)
        thresholds = {}
        thresholds[:distance] = normalize_distance_option(options[:threshold_distance], "distance")
        thresholds[:afferent] = normalize_coupling_option(options[:threshold_afferent], "afferent")
        thresholds[:efferent] = normalize_coupling_option(options[:threshold_efferent], "efferent")
        fail_distance = normalize_fail_above_distance(options)
        thresholds[:distance] = fail_distance if fail_distance
        thresholds.compact
      end

      def normalize_distance_option(raw, name)
        return nil if raw.nil?

        distance = Float(raw)
        return distance if distance.between?(0.0, 1.0)

        raise InvalidArgument.new("#{name} threshold must be between 0.0 and 1.0",
                                  parameter: "threshold_#{name}")
      rescue ArgumentError, TypeError
        raise InvalidArgument.new("#{name} threshold must be a number between 0.0 and 1.0",
                                  parameter: "threshold_#{name}")
      end

      def normalize_coupling_option(raw, name)
        return nil if raw.nil?
        return raw if raw.is_a?(Integer) && !raw.negative?

        raise InvalidArgument.new("#{name} threshold must be a non-negative integer",
                                  parameter: "threshold_#{name}")
      end

      def normalize_fail_above_distance(options)
        return nil if options[:fail_above_distance].nil?

        normalize_distance_option(options[:fail_above_distance], "fail_above_distance")
      end
    end
  end
end
