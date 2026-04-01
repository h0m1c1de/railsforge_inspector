# frozen_string_literal: true

# rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength

require 'pathname'
require 'fileutils'

module RailsforgeInspector
  # Orchestrates log parsing and runs all analyzers, then builds the report.
  class Scanner
    def initialize(log_path: nil)
      @log_path = log_path || RailsforgeInspector.configuration.log_path
    end

    require 'json'

    # Run the scanner and return the requested format.
    # format: :text (default), :json, :sarif
    # write_to: optional file path to write the output to (string)
    # redact: when true, attempts to redact PII (IDs, quoted strings, IPs)
    def run(format: :text, write_to: nil, redact: false)
      lines = read_log_lines

      slow_endpoints = Analyzers::SlowEndpointsAnalyzer.new(lines).analyze
      n_plus_ones    = Analyzers::NPlusOneAnalyzer.new(lines).analyze
      job_retries    = Analyzers::JobRetryAnalyzer.new(lines).analyze
      db_hotspots    = Analyzers::DatabaseHotspotAnalyzer.new(lines).analyze

      cost_estimate = CostEstimator.new(
        slow_endpoints: slow_endpoints,
        n_plus_ones: n_plus_ones,
        job_retries: job_retries,
        db_hotspots: db_hotspots
      ).estimate

      report = Report.new(
        slow_endpoints: slow_endpoints,
        n_plus_ones: n_plus_ones,
        job_retries: job_retries,
        db_hotspots: db_hotspots,
        cost_estimate: cost_estimate
      )

      out = case format.to_sym
            when :text
              redact ? report.render_redacted : report.render
            when :json
              JSON.pretty_generate(report.to_h(redact: redact))
            when :sarif
              JSON.pretty_generate(report.to_sarif_hash(redact: redact))
            else
              warn "Unknown format: #{format}; falling back to text"
              redact ? report.render_redacted : report.render
            end

      if write_to
        begin
          dir = File.dirname(write_to)
          FileUtils.mkdir_p(dir) unless ['.', '/'].include?(dir)
          File.write(write_to, out)
        rescue Errno::EACCES => e
          warn "⚠️  Cannot write report to #{write_to}: #{e.message}"
        rescue SystemCallError => e
          warn "⚠️  Cannot write report to #{write_to}: #{e.message}"
        end
      end

      out
    end

    private

    def read_log_lines
      path = Pathname.new(@log_path)

      unless path.exist?
        warn "⚠️  Log file not found: #{@log_path}"
        return []
      end

      # Return an enumerator that opens the file and yields chomped lines.
      # The enumerator's block is executed on each external iteration, so
      # analyzers can iterate the returned object multiple times without
      # exhausting a single file handle.
      Enumerator.new do |yielder|
        path.open('r') do |f|
          f.each_line(chomp: true) { |l| yielder << l }
        end
      end
    rescue Errno::EACCES => e
      warn "⚠️  Cannot read log file: #{e.message}"
      []
    end
  end
end
# rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength
