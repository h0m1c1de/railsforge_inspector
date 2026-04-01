# frozen_string_literal: true

module RailsforgeInspector
  module Analyzers
    # Detects background job retries from Sidekiq-style log lines.
    #
    # Recognized patterns:
    #   Sidekiq:  "MyJob JID-abc WARN: retry 3 / 25"
    #             "MyJob JID-abc retry count=3"
    #   Generic:  "Retrying MyJob (attempt 3)"
    class JobRetryAnalyzer
      SIDEKIQ_RE   = /(\w+Job)\s+JID-\w+.*?(?:WARN|INFO).*?retr/i.freeze
      SIDEKIQ_RE2  = /(\w+Job)\s+JID-\w+.*?retry\s+count=(\d+)/i.freeze
      GENERIC_RE   = /Retr(?:y|ying)\s+(\w+Job)/i.freeze

      # Result: immutable value object representing a job retry aggregate
      class Result
        attr_reader :job_class, :retry_count

        def initialize(job_class:, retry_count:)
          @job_class = job_class
          @retry_count = retry_count
          freeze
        end
      end

      def initialize(log_lines, threshold: RailsforgeInspector.configuration.job_retry_threshold)
        @log_lines = log_lines
        @threshold = threshold
      end

      def analyze
        counts = count_retries

        results = counts.map { |job, count| Result.new(job_class: job, retry_count: count) }

        results.select { |r| r.retry_count >= @threshold }.sort_by { |r| -r.retry_count }
      end

      # rubocop:disable Metrics/MethodLength
      def count_retries
        counts = Hash.new(0)

        @log_lines.each do |line|
          if (m = SIDEKIQ_RE2.match(line))
            counts[m[1]] += 1
          elsif SIDEKIQ_RE.match(line)
            counts[Regexp.last_match(1)] += 1
          elsif (m = GENERIC_RE.match(line))
            counts[m[1]] += 1
          end
        end

        counts
      end
      # rubocop:enable Metrics/MethodLength
    end
  end
end
