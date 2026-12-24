# frozen_string_literal: true

require 'railsforge_inspector/analyzers/base'

module RailsforgeInspector
  module Analyzers
    # Counts what the log contained, so a report can say what it could not see.
    class CoverageAnalyzer < Base
      Result = Struct.new(:requests, :queries, :job_lines, keyword_init: true) do
        def empty?
          requests.zero? && queries.zero? && job_lines.zero?
        end
      end

      JOB_LINE = /
        \bclass=[A-Z][\w:]*.*:\s(?:start|done|fail)\s*\z |
        "msg":"(?:start|done|fail)" |
        \sJID-\w+\s |
        \(Job\sID:\s
      /x.freeze

      attr_reader :results

      def initialize
        super
        @results = Result.new(requests: 0, queries: 0, job_lines: 0)
      end

      def on_line(message)
        results.job_lines += 1 if JOB_LINE.match?(message)
      end

      def on_query(_query)
        results.queries += 1
      end

      def on_request(_request)
        results.requests += 1
      end
    end
  end
end
