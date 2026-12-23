# frozen_string_literal: true

require_relative 'lib/railsforge_inspector/version'

Gem::Specification.new do |spec|
  spec.name          = 'railsforge_inspector'
  spec.version       = RailsforgeInspector::VERSION
  spec.authors       = ['railsforge']
  spec.email         = ['sam@railsforge.ai']

  spec.summary       = 'Finds slow endpoints, N+1 queries, and failing jobs in Rails logs'
  spec.description   = 'Reads Rails and Sidekiq logs and reports slow endpoints, repeated queries, ' \
                       'and failing jobs. Reports hold query shapes, never the values.'
  spec.homepage      = 'https://github.com/h0m1c1de/railsforge_inspector'
  spec.license       = 'MIT'
  spec.required_ruby_version = '>= 2.7.0'

  spec.files = Dir[
    'lib/railsforge_inspector.rb',
    'lib/railsforge_inspector/**/*.rb',
    'lib/tasks/railsforge.rake',
    'exe/*',
    'schema/*',
    'CHANGELOG.md',
    'README.md',
    'railsforge_inspector.gemspec'
  ]

  spec.bindir = 'exe'
  spec.executables = ['railsforge_inspector']
  spec.require_paths = ['lib']

  spec.add_dependency 'rake', '>= 12.0'
end
