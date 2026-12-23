# frozen_string_literal: true

require 'fileutils'
require 'json'

module RailsforgeInspector
  # Reads a log file, runs every analyzer, and returns the report.
  class Scanner
    FORMATS = %i[text json sarif].freeze
    ANALYZERS = {
      coverage: Analyzers::CoverageAnalyzer,
      slow_endpoints: Analyzers::SlowEndpointsAnalyzer,
      query_counts: Analyzers::QueryCountAnalyzer,
      n_plus_ones: Analyzers::NPlusOneAnalyzer,
      job_failures: Analyzers::JobFailureAnalyzer,
      db_hotspots: Analyzers::DatabaseHotspotAnalyzer
    }.freeze

    def initialize(log_path: nil)
      @log_path = (log_path || RailsforgeInspector.configuration.log_path).to_s
    end

    # Returns the report as a string, and also writes it to `write_to` if given.
    def run(format: :text, write_to: nil)
      format = format.to_sym
      raise Error, "Unknown format: #{format}. Use #{FORMATS.join(', ')}." unless FORMATS.include?(format)

      output = render(build_report, format)
      write(output, write_to) if write_to
      output
    end

    private

    # The file is streamed, so a large log is never held in memory.
    def build_report
      analyzers = ANALYZERS.transform_values(&:new)
      RequestLog.new(File.foreach(@log_path)).read(analyzers.values)
      Report.new(**analyzers.transform_values(&:results))
    rescue SystemCallError => e
      raise Error, "Cannot read the log file: #{e.message}"
    end

    def render(report, format)
      case format
      when :json then JSON.pretty_generate(report.to_h)
      when :sarif then JSON.pretty_generate(report.to_sarif_hash)
      else report.render
      end
    end

    def write(output, path)
      FileUtils.mkdir_p(File.dirname(path))
      File.write(path, output)
    rescue SystemCallError => e
      raise Error, "Cannot write the report: #{e.message}"
    end
  end
end
