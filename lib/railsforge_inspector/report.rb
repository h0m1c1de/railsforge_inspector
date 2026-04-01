# frozen_string_literal: true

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

      lines << ""
      lines << "🚨 Rails Performance Report"
      lines << "=" * 50

      lines << ""
      lines << cost_summary

      lines << ""
      lines << "Top Issues:"
      lines << ""

      issue_number = 1

      issue_number = render_slow_endpoints(lines, issue_number)
      issue_number = render_n_plus_ones(lines, issue_number)
      issue_number = render_job_retries(lines, issue_number)
      render_db_hotspots(lines, issue_number)

      lines << ""
      lines << "Recommendations:"
      lines << ""
      lines.concat(recommendations)
      lines << ""

      lines.join("\n")
    end

    private

    def cost_summary
      if @cost_estimate.low_usd > 0 || @cost_estimate.high_usd > 0
        low  = format_usd(@cost_estimate.low_usd)
        high = format_usd(@cost_estimate.high_usd)
        "Estimated Waste: #{low} - #{high}/month"
      else
        "Estimated Waste: $0 (no significant issues detected)"
      end
    end

    def render_slow_endpoints(lines, n)
      return n if @slow_endpoints.empty?

      lines << "#{n}. Slow Endpoints (top #{@slow_endpoints.size}):"
      @slow_endpoints.each do |ep|
        lines << "   #{ep.endpoint}"
        lines << "   Avg: #{format_ms(ep.avg_ms)}  (#{ep.count} request#{"s" if ep.count != 1})"
        lines << ""
      end
      n + 1
    end

    def render_n_plus_ones(lines, n)
      return n if @n_plus_ones.empty?

      lines << "#{n}. N+1 Queries:"
      @n_plus_ones.each do |r|
        lines << "   #{r.location}  →  #{r.table} (#{r.count} repeated queries)"
      end
      lines << ""
      n + 1
    end

    def render_job_retries(lines, n)
      return n if @job_retries.empty?

      lines << "#{n}. Job Retries:"
      @job_retries.each do |job|
        lines << "   #{job.job_class} (#{job.retry_count} retries in log)"
      end
      lines << ""
      n + 1
    end

    def render_db_hotspots(lines, n)
      return n if @db_hotspots.empty?

      lines << "#{n}. DB Hotspots (top #{@db_hotspots.size}):"
      @db_hotspots.each do |hs|
        scan_flag = hs.likely_full_scan ? " ⚠️  likely full table scan" : ""
        avg_ms_str = hs.count > 0 ? format_ms(hs.total_ms / hs.count) : "?ms"
        lines << "   [#{hs.count}x #{avg_ms_str}]#{scan_flag}"
        lines << "   #{truncate(hs.query, 120)}"
        lines << ""
      end
      n + 1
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

      recs << "* No critical issues detected — keep monitoring!" if recs.empty?

      recs
    end

    def format_usd(amount)
      "$#{format("%.0f", amount)}"
    end

    def format_ms(ms)
      ms >= 1000 ? "#{format("%.2f", ms / 1000.0)}s" : "#{format("%.0f", ms)}ms"
    end

    def truncate(str, length)
      str.length > length ? "#{str[0, length - 3]}..." : str
    end

    def extract_table(sql)
      sql.match(/FROM\s+"?(\w+)"?/i)&.captures&.first || "unknown"
    end
  end
end
