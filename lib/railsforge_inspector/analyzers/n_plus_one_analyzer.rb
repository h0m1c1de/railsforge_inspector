# frozen_string_literal: true

require 'railsforge_inspector/analyzers/base'

module RailsforgeInspector
  module Analyzers
    # Finds the same query, apart from its values, repeated within one request.
    # Needs SQL in the log, which Rails writes at the debug level.
    class NPlusOneAnalyzer < Base
      # `repeats` is the most repeats seen in one request.
      Result = Struct.new(:location, :table, :query, :repeats, :requests, keyword_init: true)

      TOP_N = 10

      def initialize(threshold: RailsforgeInspector.configuration.n_plus_one_threshold)
        super()
        @threshold = threshold
        @seen = Hash.new { |hash, key| hash[key] = { repeats: 0, requests: 0 } }
      end

      def on_request(request)
        request.shapes.each do |shape, count|
          record(@seen[[request.endpoint, shape]], count) if count > @threshold
        end
      end

      def results
        @seen.map { |(location, shape), seen| build_result(location, shape, seen) }
             .max_by(TOP_N) { |result| result.repeats * result.requests }
      end

      private

      def record(seen, count)
        seen[:repeats] = [seen[:repeats], count].max
        seen[:requests] += 1
      end

      def build_result(location, shape, seen)
        Result.new(location: location, query: shape, table: SqlShape.table(shape) || 'unknown', **seen)
      end
    end
  end
end
