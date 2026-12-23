# frozen_string_literal: true

require 'railsforge_inspector/analyzers/base'

module RailsforgeInspector
  module Analyzers
    # Finds endpoints whose 95th percentile response time passes the threshold,
    # ranked by the total time they cost.
    class SlowEndpointsAnalyzer < Base
      Result = Struct.new(:endpoint, :requests, :avg_ms, :p95_ms, :total_ms, keyword_init: true)

      TOP_N = 10

      def initialize(threshold: RailsforgeInspector.configuration.slow_endpoint_threshold_ms)
        super()
        @threshold = threshold
        @durations = Hash.new { |hash, endpoint| hash[endpoint] = [] }
      end

      def on_request(request)
        @durations[request.endpoint] << request.duration_ms if request.duration_ms
      end

      def results
        @durations.map { |endpoint, values| build_result(endpoint, values) }
                  .select { |result| result.p95_ms >= @threshold }
                  .max_by(TOP_N, &:total_ms)
      end

      private

      def build_result(endpoint, values)
        total = values.sum
        p95 = values.sort[(values.size * 0.95).ceil - 1]
        Result.new(endpoint: endpoint, requests: values.size, avg_ms: (total / values.size).round(1),
                   p95_ms: p95.round(1), total_ms: total.round(1))
      end
    end
  end
end
