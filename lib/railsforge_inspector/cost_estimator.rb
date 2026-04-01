# frozen_string_literal: true

# rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength, Metrics/PerceivedComplexity, Layout/LineLength

module RailsforgeInspector
  # Estimates monthly infrastructure cost waste based on analyzer findings.
  #
  # All estimates are simple heuristics and are intentionally conservative.
  # They are meant to provide order-of-magnitude guidance, not precise billing.
  class CostEstimator
    # Baseline assumptions (adjustable via future config)
    CPU_COST_PER_HOUR_USD = 0.048 # ~t3.medium on-demand
    WORKER_COST_PER_HOUR_USD = 0.024  # smaller worker instance
    DB_COST_PER_HOUR_USD    = 0.096   # ~db.t3.medium RDS
    HOURS_PER_MONTH         = 730

    # Thresholds that trigger escalated cost estimates
    VERY_SLOW_MS            = 3_000   # endpoint > 3 s
    SLOW_MS                 = 1_000   # endpoint > 1 s
    HIGH_RETRY_COUNT        = 50
    MEDIUM_RETRY_COUNT      = 20
    FULL_SCAN_PENALTY_USD   = 50      # per full-scan hotspot per month

    # EstimateResult: immutable value object containing low/high totals and breakdown
    class EstimateResult
      attr_reader :low_usd, :high_usd, :breakdown

      def initialize(low_usd:, high_usd:, breakdown:)
        @low_usd = low_usd
        @high_usd = high_usd
        @breakdown = breakdown
        freeze
      end
    end

    def initialize(slow_endpoints:, n_plus_ones:, job_retries:, db_hotspots:)
      @slow_endpoints = slow_endpoints
      @n_plus_ones    = n_plus_ones
      @job_retries    = job_retries
      @db_hotspots    = db_hotspots
    end

    def estimate
      breakdown = {}

      # --- Slow endpoints → extra CPU time --------------------------------
      slow_cost_low  = 0.0
      slow_cost_high = 0.0

      @slow_endpoints.each do |ep|
        multiplier = if ep.avg_ms >= VERY_SLOW_MS
                       3.0
                     else
                       ep.avg_ms >= SLOW_MS ? 1.5 : 0.5
                     end
        # Assume the endpoint is hit ~1000 times/day => extra CPU seconds/month
        extra_cpu_hours = (ep.avg_ms / 1000.0) * 1_000 * 30 / 3600.0 * multiplier
        cost = extra_cpu_hours * CPU_COST_PER_HOUR_USD
        slow_cost_low  += cost * 0.8
        slow_cost_high += cost * 2.0
      end

      breakdown[:slow_endpoints] = [slow_cost_low.round(2), slow_cost_high.round(2)] unless @slow_endpoints.empty?

      # --- N+1 queries → extra DB time ------------------------------------
      n1_cost_low  = 0.0
      n1_cost_high = 0.0

      @n_plus_ones.each do |n1|
        # Each N+1 per request roughly doubles query load on that table
        extra_db_hours = (n1.count / 100.0) * HOURS_PER_MONTH * 0.01
        cost = extra_db_hours * DB_COST_PER_HOUR_USD
        n1_cost_low  += cost * 0.5
        n1_cost_high += cost * 2.0
      end

      breakdown[:n_plus_ones] = [n1_cost_low.round(2), n1_cost_high.round(2)] unless @n_plus_ones.empty?

      # --- Job retries → duplicated worker cost ---------------------------
      retry_cost_low  = 0.0
      retry_cost_high = 0.0

      @job_retries.each do |job|
        multiplier = job.retry_count >= HIGH_RETRY_COUNT ? 3.0 : 1.5
        extra_worker_hours = (job.retry_count / 10.0) * HOURS_PER_MONTH * 0.005
        cost = extra_worker_hours * WORKER_COST_PER_HOUR_USD * multiplier
        retry_cost_low  += cost * 0.7
        retry_cost_high += cost * 2.0
      end

      breakdown[:job_retries] = [retry_cost_low.round(2), retry_cost_high.round(2)] unless @job_retries.empty?

      # --- DB hotspots / full table scans ---------------------------------
      db_cost_low  = 0.0
      db_cost_high = 0.0

      @db_hotspots.each do |hs|
        base = hs.likely_full_scan ? FULL_SCAN_PENALTY_USD : (hs.count / 1000.0) * DB_COST_PER_HOUR_USD * HOURS_PER_MONTH * 0.01
        db_cost_low  += (base * 0.5).round(2)
        db_cost_high += (base * 2.0).round(2)
      end

      breakdown[:db_hotspots] = [db_cost_low.round(2), db_cost_high.round(2)] unless @db_hotspots.empty?

      total_low  = breakdown.values.sum { |v| v[0] }.round(2)
      total_high = breakdown.values.sum { |v| v[1] }.round(2)

      EstimateResult.new(low_usd: total_low, high_usd: total_high, breakdown: breakdown)
    end
  end
end
# rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength, Metrics/PerceivedComplexity, Layout/LineLength
