# frozen_string_literal: true

module RailsforgeInspector
  # Public: Runtime configuration for RailsforgeInspector. Configure thresholds
  # and log path via `RailsforgeInspector.configure` in your initializer.
  class Configuration
    attr_accessor :log_path, :slow_endpoint_threshold_ms, :n_plus_one_threshold,
                  :job_retry_threshold

    def initialize
      @log_path = 'log/production.log'
      @slow_endpoint_threshold_ms = 1000
      @n_plus_one_threshold      = 5
      @job_retry_threshold       = 10
    end
  end
end
