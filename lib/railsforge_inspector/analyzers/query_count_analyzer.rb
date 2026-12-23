# frozen_string_literal: true

require 'railsforge_inspector/analyzers/base'

module RailsforgeInspector
  module Analyzers
    # Finds endpoints that run many queries per request, the usual sign of an
    # N+1. Rails 7.2 and later print the count at the default production log
    # level, so this works without SQL in the log.
    class QueryCountAnalyzer < Base
      Result = Struct.new(:endpoint, :requests, :avg_queries, :max_queries, keyword_init: true)

      TOP_N = 10

      def initialize(threshold: RailsforgeInspector.configuration.query_count_threshold)
        super()
        @threshold = threshold
        @totals = Hash.new { |hash, endpoint| hash[endpoint] = { requests: 0, sum: 0, max: 0 } }
      end

      def on_request(request)
        total = @totals[request.endpoint]
        total[:requests] += 1
        total[:sum] += request.queries
        total[:max] = [total[:max], request.queries].max
      end

      def results
        @totals.map { |endpoint, total| build_result(endpoint, total) }
               .select { |result| result.max_queries >= @threshold }
               .max_by(TOP_N) { |result| result.avg_queries * result.requests }
      end

      private

      def build_result(endpoint, total)
        Result.new(endpoint: endpoint, requests: total[:requests], max_queries: total[:max],
                   avg_queries: (total[:sum].to_f / total[:requests]).round(1))
      end
    end
  end
end
