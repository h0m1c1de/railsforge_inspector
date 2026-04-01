# frozen_string_literal: true

require_relative "lib/railsforge_inspector/version"

Gem::Specification.new do |spec|
  spec.name          = "railsforge_inspector"
  spec.version       = RailsforgeInspector::VERSION
  spec.authors       = ["railsforge"]
  spec.email         = ["railsforge@example.com"]

  spec.summary       = "Lightweight Rails performance and cost scanning tool"
  spec.description   = "Analyzes Rails logs, queries, and background job behavior " \
                       "to produce a clear cost and performance report."
  spec.homepage      = "https://github.com/h0m1c1de/railsforge_inspector"
  spec.license       = "MIT"
  spec.required_ruby_version = ">= 2.7.0"

  spec.files = Dir[
    "lib/**/*",
    "README.md",
    "railsforge_inspector.gemspec"
  ]

  spec.require_paths = ["lib"]

  spec.add_dependency "rake", ">= 12.0"
end
