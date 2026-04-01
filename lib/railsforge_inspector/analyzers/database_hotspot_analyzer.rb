# frozen_string_literal: true

module RailsforgeInspector
  module Analyzers
    # Identifies the most frequently executed SQL queries and flags potential
    # full-table scans (queries without WHERE or LIMIT).
    #
    # SQL lines are expected in the standard Rails log format:
    #   (2.1ms)  SELECT "users".* FROM "users"
    #   User Load (1.4ms)  SELECT "users".* FROM "users" WHERE ...
    class DatabaseHotspotAnalyzer
      SQL_LINE_RE     = /\(\d+(?:\.\d+)?ms\)\s+(SELECT\s+.+)/i
      DURATION_RE     = /\((\d+(?:\.\d+)?)ms\)/
      FULL_SCAN_RE    = /SELECT\s+.+\s+FROM\s+/i
      WHERE_OR_LIMIT  = /WHERE|LIMIT|JOIN/i

      Result = Struct.new(:query, :count, :total_ms, :likely_full_scan, keyword_init: true)

      TOP_N = 10

      def initialize(log_lines)
        @log_lines = log_lines
      end

      def analyze
        stats = {}

        @log_lines.each do |line|
          next unless (m = SQL_LINE_RE.match(line))

          raw_query    = m[1].strip
          normalized   = normalize(raw_query)
          duration_ms  = DURATION_RE.match(line)&.captures&.first.to_f

          entry = stats[normalized] ||= { count: 0, total_ms: 0.0, sample: raw_query }
          entry[:count]    += 1
          entry[:total_ms] += duration_ms
        end

        stats
          .map do |normalized, data|
            Result.new(
              query:            data[:sample],
              count:            data[:count],
              total_ms:         data[:total_ms].round(1),
              likely_full_scan: full_scan?(data[:sample])
            )
          end
          .sort_by { |r| -r.count }
          .first(TOP_N)
      end

      private

      def normalize(sql)
        sql
          .gsub(/\b\d+\b/, "?")
          .gsub(/'[^']*'/, "'?'")
          .gsub(/\s+/, " ")
          .strip
          .downcase
      end

      def full_scan?(sql)
        FULL_SCAN_RE.match?(sql) && !WHERE_OR_LIMIT.match?(sql)
      end
    end
  end
end
