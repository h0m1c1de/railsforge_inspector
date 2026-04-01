# frozen_string_literal: true

namespace :railsforge do
  desc "Scan Rails logs for performance issues and estimate cost waste"
  task :scan, [:log_path] => :environment do |_task, args|
    require "railsforge_inspector"

    log_path = args[:log_path] || RailsforgeInspector.configuration.log_path
    report   = RailsforgeInspector::Scanner.new(log_path: log_path).run

    puts report
  end
end
