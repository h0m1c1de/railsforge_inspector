# frozen_string_literal: true

require 'time'
require 'railsforge_inspector/text_report'
require 'railsforge_inspector/sarif_report'

module RailsforgeInspector
  # Holds the findings and renders them as text, a hash for JSON, or SARIF.
  # Findings hold endpoint names, query shapes, and job classes, never values.
  class Report
    TITLE = 'Rails Performance Report'

    attr_reader :coverage, :slow_endpoints, :query_counts, :n_plus_ones, :job_failures, :db_hotspots

    def initialize(coverage:, slow_endpoints: [], query_counts: [], n_plus_ones: [], job_failures: [],
                   db_hotspots: [])
      @coverage = coverage
      @slow_endpoints = slow_endpoints
      @query_counts = query_counts
      @n_plus_ones = n_plus_ones
      @job_failures = job_failures
      @db_hotspots = db_hotspots
    end

    def render
      TextReport.new(self).render
    end

    def to_sarif_hash
      SarifReport.new(self).to_h
    end

    def to_h
      {
        metadata: { title: TITLE, version: VERSION, generated_at: Time.now.utc.iso8601 },
        coverage: coverage.to_h,
        notes: notes,
        **findings.transform_values { |found| found.map(&:to_h) },
        recommendations: recommendations
      }
    end

    def findings
      { slow_endpoints: slow_endpoints, query_counts: query_counts, n_plus_ones: n_plus_ones,
        job_failures: job_failures, db_hotspots: db_hotspots }
    end

    # What this log could not show, so a short report is not read as all clear.
    def notes
      return ['Nothing in this file looks like a Rails or Sidekiq log, so nothing was checked.'] if coverage.empty?

      notes = []
      notes << 'No requests were found, so endpoints were not checked.' if coverage.requests.zero?
      if coverage.queries.zero?
        notes << 'The log has no SQL, so single queries were not checked. Rails logs SQL at the debug level.'
      end
      notes << 'No job activity was found. Sidekiq usually logs to its own file.' if coverage.job_lines.zero?
      notes
    end

    def recommendations
      [*endpoint_advice, *query_advice, *job_failures.map do |job|
        "Find out why #{job.job_class} fails (#{job.failures} failed attempts)"
      end]
    end

    private

    def endpoint_advice
      slow_endpoints.map { |slow| "Profile #{slow.endpoint} (95th percentile #{slow.p95_ms.round} ms)" } +
        query_counts.map { |many| "Check #{many.endpoint} for N+1 queries (up to #{many.max_queries} per request)" }
    end

    def query_advice
      n_plus_ones.map do |found|
        "Load #{found.table} once in #{found.location} (#{found.repeats} repeats per request)"
      end +
        db_hotspots.select(&:reads_all_rows).map { |spot| "Filter, limit, or batch: #{spot.query[0, 100]}" }
    end
  end
end
