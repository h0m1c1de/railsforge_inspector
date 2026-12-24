# frozen_string_literal: true

require 'railsforge_inspector/request_log'

module RailsforgeInspector
  module Analyzers
    # An analyzer collects what it needs while the log is read once, then
    # returns its findings from `results`. Override only the hooks it needs.
    class Base
      def self.analyze(lines, **options)
        analyzer = new(**options)
        RequestLog.new(lines).read([analyzer])
        analyzer.results
      end

      def on_line(_message); end

      def on_query(_query); end

      def on_request(_request); end
    end
  end
end
