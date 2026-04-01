# frozen_string_literal: true

module RailsforgeInspector
  # Railtie integrates railsforge_inspector into a Rails app, auto-loading
  # the rake task when `rails railsforge:scan` is invoked.
  class Railtie < Rails::Railtie
    rake_tasks do
      load File.join(__dir__, "../../tasks/railsforge.rake")
    end
  end
end
