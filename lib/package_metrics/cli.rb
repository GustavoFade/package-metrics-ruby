# frozen_string_literal: true

require "fileutils"
require "optparse"

require "package_metrics/analysis"
require "package_metrics/report/csv_exporter"
require "package_metrics/report/html_exporter"
require "package_metrics/report/json_exporter"
require "package_metrics/report/summary"

module PackageMetrics
  # Command-line entry point: translates arguments into an analysis and writes
  # the configured output, returning the process exit code.
  class CLI
    VERSION_FLAGS = %w[--version -v].freeze
    HELP_FLAGS = %w[--help -h].freeze
    FORMATS = {
      "summary" => :summary, "json" => :json, "csv" => :csv, "html" => :html
    }.freeze
    DEFAULT_OUTPUT = "tmp/package_metrics/report.%<format>s"
    EXIT_SUCCESS = 0
    EXIT_GATE_VIOLATION = 1
    EXIT_USAGE = 2

    def self.run(argv, stdout: $stdout, stderr: $stderr)
      new(stdout: stdout, stderr: stderr).run(argv)
    end

    def initialize(stdout:, stderr:)
      @stdout = stdout
      @stderr = stderr
    end

    def run(argv)
      case argv.first
      when nil, *HELP_FLAGS then print_help
      when *VERSION_FLAGS then print_version
      when "analyze" then run_analyze(argv.drop(1))
      when "mcp" then run_mcp(argv.drop(1))
      else unknown_command(argv.first)
      end
    end

    private

    def run_analyze(argv)
      options = parse_analyze_options(argv)
      return print_help if @help_requested
      return print_version if @version_requested

      configuration = effective_configuration(options)
      options[:report_title] ||= configuration.report_title
      warn_configuration(configuration)

      if configuration.paths.empty?
        return usage_error("no paths provided; pass one or more paths to analyze")
      end

      report_result(
        PackageMetrics.analyze(configuration.paths, config: configuration),
        configuration, options
      )
    rescue OptionParser::ParseError, PackageMetrics::Error => e
      usage_error(e.message)
    end

    def parse_analyze_options(argv)
      options = default_options
      parser = build_parser(options)
      options[:paths] = parser.parse(argv)
      options
    end

    def default_options
      {
        paths: [],
        format: :summary,
        output: nil,
        report_title: nil,
        thresholds: {},
        fail_above_distance: nil,
        show_thresholds: false,
        config: nil,
        grouping: nil,
        excludes: []
      }
    end

    def build_parser(options)
      OptionParser.new do |parser|
        parser.banner = "Usage: package-metrics analyze [PATHS...] [options]"
        add_output_options(parser, options)
        add_configuration_options(parser, options)
        add_threshold_options(parser, options)
        add_meta_options(parser)
      end
    end

    def add_output_options(parser, options)
      parser.on("--format FORMAT", "summary (default), json, csv, or html") do |format|
        options[:format] = parse_format(format)
      end
      parser.on("--output FILE", "Destination file; - writes to stdout") do |file|
        options[:output] = file
      end
      parser.on("--report-title TITLE", "Title of the HTML report") do |title|
        options[:report_title] = validate_report_title(title)
      end
    end

    def add_configuration_options(parser, options)
      parser.on("--config FILE", "Configuration file") do |file|
        options[:config] = file
      end
      parser.on("--grouping LEVEL", "namespace, file, or class") do |value|
        options[:grouping] = parse_grouping(value)
      end
      parser.on("--exclude GLOB", "Adds an exclusion pattern (repeatable)") do |glob|
        options[:excludes] << glob
      end
    end

    def add_threshold_options(parser, options)
      parser.on("--threshold-distance N", Float, "Informational distance threshold") do |value|
        options[:thresholds][:distance] = validate_distance(value, "--threshold-distance")
      end
      parser.on("--threshold-afferent N", Integer, "Informational Ca threshold") do |value|
        options[:thresholds][:afferent] = validate_coupling(value, "--threshold-afferent")
      end
      parser.on("--threshold-efferent N", Integer, "Informational Ce threshold") do |value|
        options[:thresholds][:efferent] = validate_coupling(value, "--threshold-efferent")
      end
      parser.on("--fail-above-distance N", Float, "Exits 1 above the distance") do |value|
        options[:fail_above_distance] = validate_distance(value, "--fail-above-distance")
      end
      parser.on("--thresholds", "Prints the effective thresholds and statuses") do
        options[:show_thresholds] = true
      end
    end

    def add_meta_options(parser)
      parser.on("--version", "Prints the gem version") { @version_requested = true }
      parser.on("-h", "--help", "Prints this help") { @help_requested = true }
    end

    def parse_format(format)
      return FORMATS.fetch(format) if FORMATS.key?(format)

      raise ConfigurationError, "unsupported format: #{format}; use summary, json, csv, or html"
    end

    def validate_distance(value, flag)
      unless value.between?(0.0, 1.0)
        raise ConfigurationError, "distance threshold must be between 0.0 and 1.0 (#{flag})"
      end

      value
    end

    def validate_coupling(value, flag)
      raise ConfigurationError, "#{flag} must be a non-negative integer" if value.negative?

      value
    end

    def validate_report_title(title)
      raise ConfigurationError, "report title cannot be empty" if title.strip.empty?

      title
    end

    def parse_grouping(value)
      grouping = value.to_s.to_sym
      unless Configuration::GROUPINGS.include?(grouping)
        raise ConfigurationError, "unsupported grouping: #{value}; use namespace, file, or class"
      end

      grouping
    end

    def effective_configuration(options)
      base = load_configuration(options[:config])
      base.with_overrides(cli_overrides(options))
    end

    def load_configuration(path)
      Configuration.load(path: path)
    end

    def cli_overrides(options)
      {
        paths: options[:paths],
        excludes: options[:excludes],
        grouping: options[:grouping],
        thresholds: effective_thresholds(options),
        fail_above_distance: options[:fail_above_distance]
      }
    end

    def warn_configuration(configuration)
      configuration.warnings.each { |warning| @stderr.puts "warning: #{warning}" }
    end

    def effective_thresholds(options)
      thresholds = options[:thresholds].dup
      thresholds[:distance] = options[:fail_above_distance] if options[:fail_above_distance]
      thresholds
    end

    def report_result(result, configuration, options)
      warn_skipped(result)
      empty_scope = result.overview.package_count.zero?
      return warn_empty_scope if empty_scope && options[:format] != :html

      @stderr.puts "no Ruby files found in scope" if empty_scope
      write_main_output(result, configuration, options)
      print_thresholds(result) if options[:show_thresholds]
      gate_exit(result, options)
    end

    def write_main_output(result, configuration, options)
      text = render(result, options)
      destination = destination_for(options, configuration)

      if destination.nil? || destination == "-"
        write_stdout(text)
      else
        write_file(destination, text)
      end
    end

    def render(result, options)
      case options[:format]
      when :json then Report::JsonExporter.call(result)
      when :csv then Report::CsvExporter.call(result)
      when :html then Report::HtmlExporter.call(result, title: options[:report_title])
      else Report::Summary.call(result)
      end
    end

    def destination_for(options, configuration)
      return options[:output] if options[:output]
      return nil if options[:format] == :summary
      return html_destination(configuration) if options[:format] == :html

      format(DEFAULT_OUTPUT, format: options[:format])
    end

    def html_destination(configuration)
      configuration.report_output || format(DEFAULT_OUTPUT, format: :html)
    end

    def write_stdout(text)
      @stdout.write(text)
      @stdout.write("\n") unless text.end_with?("\n")
    end

    def write_file(path, text)
      directory = File.dirname(path)
      FileUtils.mkdir_p(directory) unless directory == "."
      File.write(path, text)
    rescue SystemCallError => e
      raise PackageMetrics::Error, "cannot write #{path}: #{e.message}"
    end

    def print_thresholds(result)
      @stdout.puts "Thresholds:"
      @stdout.puts "  #{thresholds_line(result.metadata.thresholds)}"
      @stdout.puts
      @stdout.puts "Package                      Metric        Value    Limit  Status"
      result.threshold_statuses.each { |status| @stdout.puts status_line(status) }
    end

    def thresholds_line(thresholds)
      %i[distance afferent efferent]
        .map { |metric| "#{metric}: #{display_threshold(thresholds[metric])}" }
        .join("   ")
    end

    def status_line(status)
      format(
        "%-28s %-10s %8s %8s  %s",
        status.package_name, status.metric, display_value(status.value),
        display_threshold(status.limit), status.status
      )
    end

    def display_threshold(value)
      value.nil? ? "not configured" : value.to_s
    end

    def display_value(value)
      value.is_a?(Float) ? format("%.4f", value) : value.to_s
    end

    def gate_exit(result, options)
      return EXIT_SUCCESS unless options[:fail_above_distance]
      return EXIT_SUCCESS unless result.overview.packages_above_distance.positive?

      EXIT_GATE_VIOLATION
    end

    def warn_skipped(result)
      result.skipped_files.each do |file|
        @stderr.puts "warning: skipped #{file.path} (#{file.reason}): #{file.message}"
      end
    end

    def warn_empty_scope
      @stderr.puts "no Ruby files found in scope"
      EXIT_SUCCESS
    end

    def print_version
      @stdout.puts PackageMetrics::VERSION
      EXIT_SUCCESS
    end

    def print_help
      @stdout.puts usage_text
      EXIT_SUCCESS
    end

    def usage_text
      <<~HELP
        Usage: package-metrics analyze [PATHS...] [options]
               package-metrics mcp [--transport http|stdio] [--host HOST] [--port PORT]
               package-metrics --version
               package-metrics --help

        Options:
          --format FORMAT              summary (default), json, csv, or html
          --output FILE                Destination file; - writes to stdout
          --report-title TITLE         Title of the HTML report
          --config FILE                Configuration file (default .package_metrics.yml)
          --grouping LEVEL             namespace (default), file, or class
          --exclude GLOB               Adds an exclusion pattern (repeatable)
          --threshold-distance N       Informational distance threshold
          --threshold-afferent N       Informational Ca threshold
          --threshold-efferent N       Informational Ce threshold
          --fail-above-distance N      Exits 1 when any package exceeds the distance
          --thresholds                 Prints the effective thresholds and statuses
          --version                    Prints the gem version
          -h, --help                   Prints this help
      HELP
    end

    def run_mcp(argv)
      require "package_metrics/mcp"

      Mcp::Command.run(argv, stdout: @stdout, stderr: @stderr)
    end

    def unknown_command(command)
      usage_error("unknown command: #{command}")
    end

    def usage_error(message)
      @stderr.puts message
      EXIT_USAGE
    end
  end
end
