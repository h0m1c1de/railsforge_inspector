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
      # Marks the end of a request when Rails logs a Completed line
      REQUEST_END_RE = /Completed \d{3}.*? in /.freeze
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
        aggregate_findings(collect_per_request_findings(split_into_requests)).sort_by { |r| -r.count }
      end

      def collect_per_request_findings(requests)
        requests.each_with_object([]) do |request, arr|
          controller = extract_controller(request[:lines])
          query_counts = count_select_patterns(request[:lines])

          query_counts.each do |table, count|
            next unless count > @threshold

            arr << Result.new(
              location: controller || request[:endpoint] || 'unknown',
              table: table,
              count: count
            )
          end
        end
      end

      def aggregate_findings(per_request)
        agg = Hash.new { |h, k| h[k] = { location: k[0], table: k[1], count: 0 } }
        per_request.each { |finding| increment_agg(agg, finding) }

        agg.values.map { |v| Result.new(location: v[:location], table: v[:table], count: v[:count]) }
      end

      def increment_agg(agg, finding)
        key = [finding.location, finding.table]
        agg[key][:count] += finding.count
      end

      private

      def split_into_requests
        requests = []
        current  = nil

        @log_lines.each do |line|
          if (m = REQUEST_START_RE.match(line))
            current = handle_request_start(m, requests, current)
            next
          end

          if current && REQUEST_END_RE.match(line)
            handle_request_end(line, requests, current)
            current = nil
            next
          end

          current[:lines] << line if current
        end

        requests << current if current
        requests
      end

      def handle_request_start(match, requests, current)
        requests << current if current
        { endpoint: "#{match[1]} #{match[2]}", lines: [] }
      end

      def handle_request_end(line, requests, current)
        current[:lines] << line
        requests << current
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
