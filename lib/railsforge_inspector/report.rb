# frozen_string_literal: true

require 'time'

# rubocop:disable Metrics/ClassLength, Metrics/MethodLength, Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Layout/LineLength

module RailsforgeInspector
  # Formats analyzer results and cost estimates into a human-readable report
  # suitable for STDOUT output.
  class Report
    def initialize(slow_endpoints:, n_plus_ones:, job_retries:, db_hotspots:, cost_estimate:)
      @slow_endpoints = slow_endpoints
      @n_plus_ones    = n_plus_ones
      @job_retries    = job_retries
      @db_hotspots    = db_hotspots
      @cost_estimate  = cost_estimate
    end

    def render
      lines = []

      lines << ''
      lines << '🚨 Rails Performance Report'
      lines << '=' * 50

      lines << ''
      lines << cost_summary

      lines << ''
      lines << 'Top Issues:'
      lines << ''

      issue_number = 1

      issue_number = render_slow_endpoints(lines, issue_number)
      issue_number = render_n_plus_ones(lines, issue_number)
      issue_number = render_job_retries(lines, issue_number)
      render_db_hotspots(lines, issue_number)

      lines << ''
      lines << 'Recommendations:'
      lines << ''
      lines.concat(recommendations)
      lines << ''

      lines.join("\n")
    end

    # Return a hash representation suitable for JSON serialization.
    # If `redact: true` is provided, returns a redacted version.
    def to_h(redact: false)
      base = {
        metadata: {
          title: 'Rails Performance Report',
          generated_at: Time.now.utc.iso8601
        },
        cost_estimate: {
          low_usd: @cost_estimate.low_usd,
          high_usd: @cost_estimate.high_usd,
          breakdown: @cost_estimate.breakdown
        },
        slow_endpoints: @slow_endpoints.map { |ep| { endpoint: ep.endpoint, avg_ms: ep.avg_ms, count: ep.count } },
        n_plus_ones: @n_plus_ones.map { |r| { location: r.location, table: r.table, count: r.count } },
        job_retries: @job_retries.map { |j| { job_class: j.job_class, retry_count: j.retry_count } },
        db_hotspots: @db_hotspots.map do |hs|
          { query: hs.query, count: hs.count, total_ms: hs.total_ms, likely_full_scan: hs.likely_full_scan }
        end,
        recommendations: recommendations
      }

      redact ? redact_hash(base) : base
    end

    # Build a minimal SARIF v2.1.0-compatible hash containing findings.
    # Accepts optional `redact:` to redact PII from messages/properties.
    def to_sarif_hash(redact: false)
      results = []

      @slow_endpoints.each do |ep|
        results << {
          ruleId: 'slow_endpoint',
          level: if ep.avg_ms >= 3000
                   'error'
                 else
                   ep.avg_ms >= 1000 ? 'warning' : 'note'
                 end,
          message: { text: "Slow endpoint #{ep.endpoint} avg=#{format_ms(ep.avg_ms)} count=#{ep.count}" },
          properties: { category: 'performance', endpoint: ep.endpoint, avg_ms: ep.avg_ms, count: ep.count }
        }
      end

      @n_plus_ones.each do |r|
        results << {
          ruleId: 'n_plus_one',
          level: 'warning',
          message: { text: "Possible N+1 at #{r.location} on table #{r.table} (#{r.count} repeated queries)" },
          properties: { category: 'db', location: r.location, table: r.table, count: r.count }
        }
      end

      @job_retries.each do |j|
        results << {
          ruleId: 'job_retry',
          level: j.retry_count >= 50 ? 'error' : 'warning',
          message: { text: "Job #{j.job_class} retried #{j.retry_count} times in logs" },
          properties: { category: 'background', job_class: j.job_class, retry_count: j.retry_count }
        }
      end

      @db_hotspots.each do |hs|
        results << {
          ruleId: 'db_hotspot',
          level: hs.likely_full_scan ? 'warning' : 'note',
          message: { text: "DB hotspot (#{hs.count}x) avg=#{hs.count.positive? ? format_ms(hs.total_ms / hs.count) : '?ms'}#{' full-table-scan' if hs.likely_full_scan}" },
          properties: { category: 'db', query: hs.query, count: hs.count, total_ms: hs.total_ms,
                        likely_full_scan: hs.likely_full_scan }
        }
      end

      sarif = {
        version: '2.1.0',
        '$schema' => 'https://schemastore.azurewebsites.net/schemas/json/sarif-2.1.0.json',
        runs: [
          {
            tool: { driver: { name: 'railsforge_inspector',
                              informationUri: 'https://github.com/h0m1c1de/railsforge_inspector' } },
            results: results
          }
        ]
      }

      redact ? redact_hash(sarif) : sarif
    end

    # Render redacted text output (simple rules)
    def render_redacted
      redact = true
      to_h(redact: redact).then { |h| render_from_hash(h) }
    end

    private

    # Render a human readable report from a hash (used for redacted text output)
    def render_from_hash(hash)
      lines = []
      lines << ''
      lines << hash[:metadata][:title]
      lines << '=' * 50
      lines << ''
      lines << if hash[:cost_estimate] && (hash[:cost_estimate][:low_usd].positive? || hash[:cost_estimate][:high_usd].positive?)
                 "Estimated Waste: $#{hash[:cost_estimate][:low_usd]} - $#{hash[:cost_estimate][:high_usd]}/month"
               else
                 'Estimated Waste: $0 (no significant issues detected)'
               end
      lines << ''
      lines << 'Top Issues:'
      lines << ''

      i = 1
      if hash[:slow_endpoints]&.any?
        lines << "#{i}. Slow Endpoints (top #{hash[:slow_endpoints].size}):"
        hash[:slow_endpoints].each do |ep|
          lines << "   #{ep[:endpoint]}"
          lines << "   Avg: #{ep[:avg_ms]}ms  (#{ep[:count]} request#{'s' if ep[:count] != 1})"
          lines << ''
        end
        i += 1
      end

      if hash[:n_plus_ones]&.any?
        lines << "#{i}. N+1 Queries:"
        hash[:n_plus_ones].each do |r|
          lines << "   #{r[:location]}  →  #{r[:table]} (#{r[:count]} repeated queries)"
        end
        lines << ''
        i += 1
      end

      if hash[:job_retries]&.any?
        lines << "#{i}. Job Retries:"
        hash[:job_retries].each do |j|
          lines << "   #{j[:job_class]} (#{j[:retry_count]} retries in log)"
        end
        lines << ''
        i += 1
      end

      if hash[:db_hotspots]&.any?
        lines << "#{i}. DB Hotspots (top #{hash[:db_hotspots].size}):"
        hash[:db_hotspots].each do |hs|
          lines << "   [#{hs[:count]}x]#{hs[:likely_full_scan] ? ' ⚠️  likely full table scan' : ''}"
          lines << "   #{hs[:query]}"
          lines << ''
        end
      end

      lines << ''
      lines << 'Recommendations:'
      lines << ''
      lines.concat(hash[:recommendations] || [])
      lines << ''

      lines.join("\n")
    end

    # Apply simple redaction to strings in a nested hash/array structure.
    def redact_hash(obj)
      case obj
      when String
        redact_string(obj)
      when Hash
        obj.each_with_object({}) do |(k, v), h|
          h[k] = redact_hash(v)
        end
      when Array
        obj.map { |el| redact_hash(el) }
      else
        obj
      end
    end

    # Redact IDs, quoted strings, IPs, and numeric IDs in paths.
    def redact_string(str)
      str = str.gsub(/\b\d{4,}\b/, '[REDACTED_ID]')
      str = str.gsub(/\b(?:\d{1,3}\.){3}\d{1,3}\b/, '[REDACTED_IP]')
      str = str.gsub(/'[^"]*'|"[^"]*"/, "'[REDACTED]'")
      str.gsub(/:\w{8}-\w{4}-\w{4}-\w{4}-\w{12}/i, ':[REDACTED_UUID]')
    end

    def cost_summary
      if @cost_estimate.low_usd.positive? || @cost_estimate.high_usd.positive?
        low  = format_usd(@cost_estimate.low_usd)
        high = format_usd(@cost_estimate.high_usd)
        "Estimated Waste: #{low} - #{high}/month"
      else
        'Estimated Waste: $0 (no significant issues detected)'
      end
    end

    def render_slow_endpoints(lines, count)
      return count if @slow_endpoints.empty?

      lines << "#{count}. Slow Endpoints (top #{@slow_endpoints.size}):"
      @slow_endpoints.each do |ep|
        lines << "   #{ep.endpoint}"
        lines << "   Avg: #{format_ms(ep.avg_ms)}  (#{ep.count} request#{'s' if ep.count != 1})"
        lines << ''
      end
      count + 1
    end

    def render_n_plus_ones(lines, count)
      return count if @n_plus_ones.empty?

      lines << "#{count}. N+1 Queries:"
      @n_plus_ones.each do |r|
        lines << "   #{r.location}  →  #{r.table} (#{r.count} repeated queries)"
      end
      lines << ''
      count + 1
    end

    def render_job_retries(lines, count)
      return count if @job_retries.empty?

      lines << "#{count}. Job Retries:"
      @job_retries.each do |job|
        lines << "   #{job.job_class} (#{job.retry_count} retries in log)"
      end
      lines << ''
      count + 1
    end

    def render_db_hotspots(lines, count)
      return count if @db_hotspots.empty?

      lines << "#{count}. DB Hotspots (top #{@db_hotspots.size}):"
      @db_hotspots.each do |hs|
        scan_flag = hs.likely_full_scan ? ' ⚠️  likely full table scan' : ''
        avg_ms_str = hs.count.positive? ? format_ms(hs.total_ms / hs.count) : '?ms'
        lines << "   [#{hs.count}x #{avg_ms_str}]#{scan_flag}"
        lines << "   #{truncate(hs.query, 120)}"
        lines << ''
      end
      count + 1
    end

    def recommendations
      recs = []

      @n_plus_ones.each do |r|
        recs << "* Add eager loading to #{r.location} (#{r.table} queried #{r.count}x)"
      end

      @job_retries.each do |job|
        recs << "* Fix retry logic or error handling in #{job.job_class}"
      end

      @db_hotspots.select(&:likely_full_scan).each do |hs|
        table = extract_table(hs.query)
        recs << "* Add indexes to #{table} table (full table scan detected)"
      end

      @slow_endpoints.each do |ep|
        recs << "* Investigate slow response for #{ep.endpoint} (avg #{format_ms(ep.avg_ms)})" if ep.avg_ms >= 1000
      end

      recs << '* No critical issues detected — keep monitoring!' if recs.empty?

      recs
    end

    def format_usd(amount)
      "$#{format('%.0f', amount)}"
    end

    def format_ms(millis)
      millis >= 1000 ? "#{format('%.2f', millis / 1000.0)}s" : "#{format('%.0f', millis)}ms"
    end

    def truncate(str, length)
      str.length > length ? "#{str[0, length - 3]}..." : str
    end

    def extract_table(sql)
      sql.match(/FROM\s+"?(\w+)"?/i)&.captures&.first || 'unknown'
    end
  end
end
# rubocop:enable Metrics/ClassLength, Metrics/MethodLength, Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Layout/LineLength
