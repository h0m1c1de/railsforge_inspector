# frozen_string_literal: true

## SimpleCov: enable before loading app code so coverage is accurate
if ENV['COVERAGE']
  require 'simplecov'
  SimpleCov.start do
    add_filter '/spec/'
    add_group 'Analyzers', 'lib/railsforge_inspector/analyzers'
    add_group 'Core', 'lib/railsforge_inspector'
  end
  puts '== SimpleCov enabled: writing coverage to coverage/index.html =='
end

require 'bundler/setup'
require 'railsforge_inspector'

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups
  config.filter_run_when_matching :focus
  config.example_status_persistence_file_path = 'spec/examples.txt'
  config.disable_monkey_patching!
  config.warnings = true

  config.order = :random
  Kernel.srand config.seed
end
