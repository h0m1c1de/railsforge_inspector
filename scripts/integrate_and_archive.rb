#!/usr/bin/env ruby
# frozen_string_literal: true

# Simple integration example: run scanner, write JSON, gzip it and optionally scp to remote.

require 'English'
require 'fileutils'
require 'railsforge_inspector'

if ARGV.empty?
  puts "Usage: #{$PROGRAM_NAME} /path/to/logfile.json [remote_user@host:/path/to/dir]"
  exit 1
end

log_path = ARGV[0]
remote = ARGV[1]

timestamp = Time.now.utc.strftime('%Y%m%dT%H%M%SZ')
out_dir = 'reports'
FileUtils.mkdir_p(out_dir)
json_path = File.join(out_dir, "railsforge_report_#{timestamp}.json")

puts "Scanning #{log_path} -> #{json_path}"
RailsforgeInspector::Scanner.new(log_path: log_path).run(format: :json, write_to: json_path)

gz_path = "#{json_path}.gz"
puts "Compressing to #{gz_path}"
Zlib = require('zlib') unless defined?(Zlib)
File.open(json_path, 'rb') do |f_in|
  File.open(gz_path, 'wb') do |f_out|
    gz = Zlib::GzipWriter.new(f_out)
    gz.write(f_in.read)
    gz.close
  end
end

if remote
  puts "Uploading to #{remote} (using scp)"
  system('scp', gz_path, remote)
  puts "Upload finished (exit: #{$CHILD_STATUS.exitstatus})"
end

puts "Done: #{gz_path}"
