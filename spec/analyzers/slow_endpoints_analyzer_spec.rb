# frozen_string_literal: true

# rubocop:disable Metrics/BlockLength

require 'spec_helper'
require 'railsforge_inspector/analyzers/slow_endpoints_analyzer'

RSpec.describe RailsforgeInspector::Analyzers::SlowEndpointsAnalyzer do
  subject(:analyzer) { described_class.new(log_lines) }

  context 'with standard Rails log format' do
    let(:log_lines) do
      [
        'Started GET "/orders" for 127.0.0.1 at 2024-01-01 00:00:00',
        'Processing by OrdersController#index as HTML',
        'Completed 200 OK in 1823ms (Views: 120.1ms | ActiveRecord: 340.0ms)',
        'Started GET "/orders" for 127.0.0.1 at 2024-01-01 00:00:01',
        'Processing by OrdersController#index as HTML',
        'Completed 200 OK in 2100ms (Views: 200.0ms | ActiveRecord: 400.0ms)',
        'Started GET "/users" for 127.0.0.1 at 2024-01-01 00:00:02',
        'Processing by UsersController#index as HTML',
        'Completed 200 OK in 300ms (Views: 50.0ms | ActiveRecord: 100.0ms)'
      ]
    end

    it 'returns results sorted by avg_ms descending' do
      results = analyzer.analyze
      expect(results.first.endpoint).to include('/orders')
      expect(results.first.avg_ms).to be >= results.last.avg_ms
    end

    it 'calculates the correct average' do
      results = analyzer.analyze
      orders_result = results.find { |r| r.endpoint.include?('/orders') }
      expect(orders_result.avg_ms).to eq(1961.5)
    end

    it 'counts request occurrences' do
      results = analyzer.analyze
      orders_result = results.find { |r| r.endpoint.include?('/orders') }
      expect(orders_result.count).to eq(2)
    end

    it 'returns at most 10 results' do
      expect(analyzer.analyze.size).to be <= 10
    end
  end

  context 'with lograge-style log lines' do
    let(:log_lines) do
      [
        'method=GET path=/dashboard status=200 duration=950.0 db=120.0',
        'method=POST path=/sessions status=302 duration=350.0 db=30.0'
      ]
    end

    subject(:analyzer) { described_class.new(log_lines, threshold: 0) }

    it 'parses lograge lines' do
      results = analyzer.analyze
      expect(results.map(&:endpoint)).to include('GET /dashboard')
    end

    it 'sorts by duration descending' do
      results = analyzer.analyze
      expect(results.first.endpoint).to eq('GET /dashboard')
    end
  end

  context 'with empty log' do
    let(:log_lines) { [] }

    it 'returns empty array' do
      expect(analyzer.analyze).to eq([])
    end
  end
end

# rubocop:enable Metrics/BlockLength
