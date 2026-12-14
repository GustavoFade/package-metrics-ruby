# frozen_string_literal: true

require "optparse"

require "package_metrics/analysis"
require "package_metrics/report/summary"

module PackageMetrics
  # Command-line entry point: translates arguments into an analysis and writes
  # the configured output, returning the process exit code.
  class CLI
    VERSION_FLAGS = %w[--version -v].freeze
    HELP_FLAGS = %w[--help -h].freeze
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
      else unknown_command(argv.first)
      end
    end

    private

    def run_analyze(argv)
      options = parse_analyze_options(argv)
      return print_help if @help_requested
      return print_version if @version_requested

      if options[:paths].empty?
        return usage_error("no paths provided; pass one or more paths to analyze")
      end

      report_result(PackageMetrics.analyze(options[:paths]))
    rescue OptionParser::ParseError, PackageMetrics::Error => e
      usage_error(e.message)
    end

    def parse_analyze_options(argv)
      parser = OptionParser.new do |options|
        options.banner = "Usage: package-metrics analyze [PATHS...] [options]"
        options.on("--version", "Prints the gem version") { @version_requested = true }
        options.on("-h", "--help", "Prints this help") { @help_requested = true }
      end
      { paths: parser.parse(argv) }
    end

    def report_result(result)
      warn_skipped(result)
      return warn_empty_scope if result.overview.package_count.zero?

      @stdout.puts Report::Summary.call(result)
      EXIT_SUCCESS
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
               package-metrics --version
               package-metrics --help

        Options:
          --version   Prints the gem version
          -h, --help  Prints this help
      HELP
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
