# frozen_string_literal: true

require "pathname"

module RailsforgeInspector
  # Orchestrates log parsing and runs all analyzers, then builds the report.
  class Scanner
    def initialize(log_path: nil)
      @log_path = log_path || RailsforgeInspector.configuration.log_path
    end

    def run
      lines = read_log_lines

      slow_endpoints = Analyzers::SlowEndpointsAnalyzer.new(lines).analyze
      n_plus_ones    = Analyzers::NPlusOneAnalyzer.new(lines).analyze
      job_retries    = Analyzers::JobRetryAnalyzer.new(lines).analyze
      db_hotspots    = Analyzers::DatabaseHotspotAnalyzer.new(lines).analyze

      cost_estimate = CostEstimator.new(
        slow_endpoints: slow_endpoints,
        n_plus_ones:    n_plus_ones,
        job_retries:    job_retries,
        db_hotspots:    db_hotspots
      ).estimate

      Report.new(
        slow_endpoints: slow_endpoints,
        n_plus_ones:    n_plus_ones,
        job_retries:    job_retries,
        db_hotspots:    db_hotspots,
        cost_estimate:  cost_estimate
      ).render
    end

    private

    def read_log_lines
      path = Pathname.new(@log_path)

      unless path.exist?
        warn "⚠️  Log file not found: #{@log_path}"
        return []
      end

      path.readlines(chomp: true)
    rescue Errno::EACCES => e
      warn "⚠️  Cannot read log file: #{e.message}"
      []
    end
  end
end
