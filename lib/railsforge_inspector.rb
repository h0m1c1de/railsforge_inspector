# frozen_string_literal: true

require 'railsforge_inspector/version'
require 'railsforge_inspector/configuration'
require 'railsforge_inspector/request_log'
require 'railsforge_inspector/analyzers/coverage_analyzer'
require 'railsforge_inspector/analyzers/slow_endpoints_analyzer'
require 'railsforge_inspector/analyzers/query_count_analyzer'
require 'railsforge_inspector/analyzers/n_plus_one_analyzer'
require 'railsforge_inspector/analyzers/job_failure_analyzer'
require 'railsforge_inspector/analyzers/database_hotspot_analyzer'
require 'railsforge_inspector/report'
require 'railsforge_inspector/scanner'

# Reads Rails and Sidekiq logs and reports what is slow, repeated, or failing.
module RailsforgeInspector
  # Raised when a log cannot be read or a report cannot be written.
  class Error < StandardError; end

  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield(configuration)
    end

    def reset_configuration!
      @configuration = Configuration.new
    end
  end
end

require 'railsforge_inspector/railtie' if defined?(Rails::Railtie)
