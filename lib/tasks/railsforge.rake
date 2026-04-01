# frozen_string_literal: true

namespace :railsforge do
  desc "Scan Rails logs for performance issues and estimate cost waste"
  # args: log_path, format (text|json|sarif), output (optional file path), redact (true|false)
  task :scan, [:log_path, :format, :output, :redact] => :environment do |_task, args|
    require "railsforge_inspector"

    log_path = args[:log_path] || RailsforgeInspector.configuration.log_path
    format   = (args[:format] || "text").to_sym
    output   = args[:output]
    redact   = args[:redact] == "true"

    result = RailsforgeInspector::Scanner.new(log_path: log_path).run(format: format, write_to: output, redact: redact)

    if output
      puts "Report written to #{output}"
    else
      puts result
    end
  end
end
