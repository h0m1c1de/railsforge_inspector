# frozen_string_literal: true

module RailsforgeInspector
  # Railtie integrates railsforge_inspector into a Rails app, auto-loading
  # the rake task when `rails railsforge:scan` is invoked.
  class Railtie < Rails::Railtie
    rake_tasks do
      # Support both locations for the rake task file during development and
      # packaged gem installs. Prefer a top-level `tasks/` dir, but fall back
      # to `lib/tasks/` if present (this makes local path-based Gemfile
      # references more resilient).
      candidates = [
        File.join(__dir__, '../../tasks/railsforge.rake'),
        File.join(__dir__, '../tasks/railsforge.rake')
      ]

      task_file = candidates.find { |p| File.exist?(p) }
      load task_file if task_file
    end
  end
end
