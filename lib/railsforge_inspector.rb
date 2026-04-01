# frozen_string_literal: true

require 'railsforge_inspector/version'
require 'railsforge_inspector/configuration'
require 'railsforge_inspector/analyzers/slow_endpoints_analyzer'
require 'railsforge_inspector/analyzers/n_plus_one_analyzer'
require 'railsforge_inspector/analyzers/job_retry_analyzer'
require 'railsforge_inspector/analyzers/database_hotspot_analyzer'
require 'railsforge_inspector/cost_estimator'
require 'railsforge_inspector/report'
require 'railsforge_inspector/scanner'

## Public: Top-level namespace for the railsforge_inspector gem.
## Provides configuration entrypoints and loads core components.
module RailsforgeInspector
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

require 'railsforge_inspector/railtie' if defined?(Rails)
