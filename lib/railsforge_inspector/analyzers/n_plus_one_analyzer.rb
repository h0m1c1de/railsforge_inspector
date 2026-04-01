# frozen_string_literal: true

# rubocop:disable Metrics/MethodLength

module RailsforgeInspector
  module Analyzers
    # Detects likely N+1 query patterns by looking for the same SELECT table
    # pattern repeating more than `threshold` times within a single request block.
    #
    # A "request block" is the lines between two "Started …" log lines.
    class NPlusOneAnalyzer
      # Matches "SELECT … FROM table_name"
      SELECT_RE = /SELECT\s+.*?\s+FROM\s+"?(\w+)"?/i.freeze
      # Marks the beginning of a new request
      REQUEST_START_RE = /Started (GET|POST|PUT|PATCH|DELETE|HEAD) "([^"]+)"/.freeze
      # Controller action being processed
      PROCESSING_RE    = /Processing by (\S+#\S+)/.freeze

      # Result: immutable value object for detected N+1 findings
      class Result
        attr_reader :location, :table, :count

        def initialize(location:, table:, count:)
          @location = location
          @table = table
          @count = count
          freeze
        end
      end

      def initialize(log_lines, threshold: RailsforgeInspector.configuration.n_plus_one_threshold)
        @log_lines = log_lines
        @threshold = threshold
      end

      def analyze
        requests = split_into_requests
        findings = []

        requests.each do |request|
          controller = extract_controller(request[:lines])
          query_counts = count_select_patterns(request[:lines])

          query_counts.each do |table, count|
            next unless count > @threshold

            findings << Result.new(
              location: controller || request[:endpoint] || 'unknown',
              table: table,
              count: count
            )
          end
        end

        findings.sort_by { |r| -r.count }
      end

      private

      def split_into_requests
        requests = []
        current  = nil

        @log_lines.each do |line|
          if (m = REQUEST_START_RE.match(line))
            requests << current if current
            current = { endpoint: "#{m[1]} #{m[2]}", lines: [] }
          end

          current[:lines] << line if current
        end

        requests << current if current
        requests
      end

      def extract_controller(lines)
        lines.each do |line|
          return Regexp.last_match(1) if PROCESSING_RE.match(line)
        end
        nil
      end

      def count_select_patterns(lines)
        counts = Hash.new(0)
        lines.each do |line|
          counts[Regexp.last_match(1)] += 1 if SELECT_RE.match(line)
        end
        counts
      end
    end
  end
end
# rubocop:enable Metrics/MethodLength
