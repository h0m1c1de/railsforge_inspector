# frozen_string_literal: true

require 'railsforge_inspector/analyzers/base'

module RailsforgeInspector
  module Analyzers
    # Ranks queries by the total time they take. Needs SQL in the log, which
    # Rails writes at the debug level.
    class DatabaseHotspotAnalyzer < Base
      # `reads_all_rows` marks a SELECT with no WHERE, LIMIT, or JOIN.
      Result = Struct.new(:query, :runs, :total_ms, :reads_all_rows, keyword_init: true) do
        def avg_ms
          (total_ms / runs).round(1)
        end
      end

      NARROWED = /\b(?:WHERE|LIMIT|JOIN)\b/i.freeze
      TOP_N = 10

      def initialize
        super
        @totals = Hash.new { |hash, shape| hash[shape] = { runs: 0, total_ms: 0.0 } }
      end

      def on_query(query)
        total = @totals[query.shape]
        total[:runs] += 1
        total[:total_ms] += query.duration_ms
      end

      def results
        @totals.map { |shape, total| build_result(shape, total) }.max_by(TOP_N, &:total_ms)
      end

      private

      def build_result(shape, total)
        Result.new(query: shape, runs: total[:runs], total_ms: total[:total_ms].round(1),
                   reads_all_rows: reads_all_rows?(shape))
      end

      def reads_all_rows?(shape)
        shape.match?(/\ASELECT\b.*\bFROM\b/i) && !NARROWED.match?(shape)
      end
    end
  end
end
