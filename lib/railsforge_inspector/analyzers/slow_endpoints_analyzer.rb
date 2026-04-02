# frozen_string_literal: true

# rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength, Metrics/PerceivedComplexity

module RailsforgeInspector
  module Analyzers
    # Parses Rails request log lines and identifies the top 10 slowest endpoints
    # by average response time.
    #
    # Expected log line format (Rails default):
    #   Completed 200 OK in 1823ms (Views: 120.1ms | ActiveRecord: 340.0ms)
    # paired with an earlier line:
    #   Processing by OrdersController#index as HTML
    # or a one-liner from Lograge / structured logs:
    #   method=GET path=/orders status=200 duration=1823.4
    class SlowEndpointsAnalyzer
      # Matches "Processing by SomeController#action as FORMAT"
      PROCESSING_RE = /Processing by (\S+) as /.freeze
      # Matches "GET /path" in routing output or lograge-style lines
      ROUTING_RE    = /Started (GET|POST|PUT|PATCH|DELETE|HEAD) "([^"]+)"/.freeze
      # Matches "Completed 200 OK in 1823ms"
      COMPLETED_RE  = /Completed \d{3}.*? in (\d+(?:\.\d+)?)ms/.freeze
      # Matches lograge / key=value style: method=GET path=/orders duration=1823.4
      LOGRAGE_RE    = /method=(\S+)\s+path=(\S+)\s+.*?duration=(\d+(?:\.\d+)?)/.freeze

      # Result: immutable value object representing slow endpoint statistics
      class Result
        attr_reader :endpoint, :avg_ms, :count

        def initialize(endpoint:, avg_ms:, count:)
          @endpoint = endpoint
          @avg_ms = avg_ms
          @count = count
          freeze
        end
      end

      def initialize(log_lines, threshold: RailsforgeInspector.configuration.slow_endpoint_threshold_ms)
        @log_lines = log_lines
        @threshold = threshold
      end

      def analyze
        stats = parse_rails_log

        # Merge parsed lograge stats by concatenating duration lists rather
        # than overwriting duplicate endpoints.
        parse_lograge_log.each do |endpoint, durations|
          (stats[endpoint] ||= []).concat(durations)
        end

        stats
          .map { |endpoint, data| Result.new(endpoint: endpoint, avg_ms: average(data), count: data.size) }
          .select { |r| r.avg_ms >= @threshold }
          .sort_by { |r| -r.avg_ms }
          .first(10)
      end

      private

      def parse_rails_log
        stats = {}
        current_endpoint = nil

        @log_lines.each do |line|
          if (m = ROUTING_RE.match(line))
            current_endpoint = "#{m[1]} #{m[2]}"
          elsif (m = PROCESSING_RE.match(line))
            # Use controller#action as fallback when routing line not seen
            current_endpoint ||= m[1]
          elsif (m = COMPLETED_RE.match(line)) && current_endpoint
            (stats[current_endpoint] ||= []) << m[1].to_f
            current_endpoint = nil
          end
        end

        stats
      end

      def parse_lograge_log
        stats = {}

        @log_lines.each do |line|
          next unless (m = LOGRAGE_RE.match(line))

          endpoint = "#{m[1]} #{m[2]}"
          (stats[endpoint] ||= []) << m[3].to_f
        end

        stats
      end

      def average(values)
        return 0.0 if values.empty?

        (values.sum / values.size).round(1)
      end
    end
  end
end
# rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/MethodLength, Metrics/PerceivedComplexity
