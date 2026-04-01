# frozen_string_literal: true

namespace :coverage do
  desc 'Run specs with coverage enabled (outputs coverage/index.html)'
  task :run do
    puts 'Running specs with coverage...'
    exec 'COVERAGE=true bundle exec rspec'
  end
end
