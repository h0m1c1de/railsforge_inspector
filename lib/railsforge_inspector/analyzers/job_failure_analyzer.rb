# frozen_string_literal: true

require 'railsforge_inspector/analyzers/base'

module RailsforgeInspector
  module Analyzers
    # Counts failed job attempts in Sidekiq and Active Job logs.
    class JobFailureAnalyzer < Base
      Result = Struct.new(:job_class, :failures, keyword_init: true)

      NAME = '(?<job>[A-Z]\w*(?:::[A-Z]\w*)*)'
      SIGNALS = {
        # Sidekiq 6 and later: "pid=1 tid=a class=HardJob jid=b elapsed=0.1 INFO: fail"
        sidekiq: /\bclass=#{NAME}\b.*: fail\s*\z/,
        sidekiq_json: /(?=.*"msg":"fail").*"class":"#{NAME}"/,
        # Sidekiq 5 and earlier: "TID-a HardWorker JID-b INFO: fail: 0.1 sec"
        sidekiq_legacy: /\b#{NAME} JID-\w+ [A-Z]+: fail/,
        active_job_error: /Error performing #{NAME} \(Job ID:/,
        active_job_retry: /Retrying #{NAME} \(Job ID:/
      }.freeze

      def initialize(threshold: RailsforgeInspector.configuration.job_failure_threshold)
        super()
        @threshold = threshold
        @counts = Hash.new { |hash, job| hash[job] = Hash.new(0) }
      end

      # Sidekiq and Active Job can both log one failure, so each signal is
      # counted on its own and only the highest is used.
      def on_line(message)
        SIGNALS.each do |signal, pattern|
          match = pattern.match(message)
          @counts[match[:job]][signal] += 1 if match
        end
      end

      def results
        @counts.map { |job, signals| Result.new(job_class: job, failures: signals.values.max) }
               .select { |result| result.failures >= @threshold }
               .sort_by { |result| -result.failures }
      end
    end
  end
end
