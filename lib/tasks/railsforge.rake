# frozen_string_literal: true

namespace :railsforge do
  desc 'Scan a Rails or Sidekiq log for performance problems'
  task :scan, %i[log_path format output] => :environment do |_task, args|
    report = RailsforgeInspector::Scanner.new(log_path: args[:log_path])
                                         .run(format: args[:format] || :text, write_to: args[:output])
    puts(args[:output] ? "Report written to #{args[:output]}" : report)
  rescue RailsforgeInspector::Error => e
    abort e.message
  end
end
