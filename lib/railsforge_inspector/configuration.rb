# frozen_string_literal: true

module RailsforgeInspector
  # Thresholds and the default log path. Change them with
  # `RailsforgeInspector.configure` in an initializer.
  class Configuration
    attr_accessor :log_path, :slow_endpoint_threshold_ms, :query_count_threshold,
                  :n_plus_one_threshold, :job_failure_threshold

    def initialize
      @log_path = 'log/production.log'
      @slow_endpoint_threshold_ms = 1000
      @query_count_threshold = 20
      @n_plus_one_threshold = 5
      @job_failure_threshold = 10
    end
  end
end
