# frozen_string_literal: true

module RailsforgeInspector
  # Converts a report to SARIF 2.1.0.
  class SarifReport
    SCHEMA = 'https://json.schemastore.org/sarif-2.1.0.json'
    RULES = {
      slow_endpoints: %w[slow_endpoint warning],
      query_counts: %w[query_count warning],
      n_plus_ones: %w[n_plus_one warning],
      job_failures: %w[job_failure warning],
      db_hotspots: %w[db_hotspot note]
    }.freeze
    HOMEPAGE = 'https://github.com/h0m1c1de/railsforge_inspector'

    def initialize(report)
      @report = report
    end

    def to_h
      driver = { name: 'railsforge_inspector', version: VERSION, informationUri: HOMEPAGE }
      { version: '2.1.0', '$schema': SCHEMA, runs: [{ tool: { driver: driver }, results: results }] }
    end

    private

    def results
      @report.findings.flat_map do |kind, found|
        rule, level = RULES.fetch(kind)
        found.map do |finding|
          { ruleId: rule, level: level, message: { text: message(finding) }, properties: finding.to_h }
        end
      end
    end

    # The first field of every finding names the endpoint, query, or job.
    def message(finding)
      subject, *details = finding.to_h.to_a
      "#{subject.last} (#{details.map { |name, value| "#{name}: #{value}" }.join(', ')})"
    end
  end
end
