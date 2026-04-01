# frozen_string_literal: true

# rubocop:disable Metrics/BlockLength

require 'spec_helper'
require 'railsforge_inspector/analyzers/database_hotspot_analyzer'

RSpec.describe RailsforgeInspector::Analyzers::DatabaseHotspotAnalyzer do
  subject(:analyzer) { described_class.new(log_lines) }

  context 'with repeated SQL queries' do
    let(:log_lines) do
      lines = []
      5.times { lines << '  (2.1ms)  SELECT "orders".* FROM "orders"' }
      3.times { lines << '  User Load (1.4ms)  SELECT "users".* FROM "users" WHERE "users"."id" = 1' }
      lines
    end

    it 'returns hotspot results' do
      results = analyzer.analyze
      expect(results).not_to be_empty
    end

    it 'sorts by frequency descending' do
      results = analyzer.analyze
      expect(results.first.count).to be >= results.last.count
    end

    it 'flags full table scans' do
      results = analyzer.analyze
      orders_result = results.find { |r| r.query.include?('orders') }
      expect(orders_result.likely_full_scan).to be true
    end

    it 'does not flag scans with WHERE clause as full table scans' do
      results = analyzer.analyze
      users_result = results.find { |r| r.query.include?('users') }
      expect(users_result.likely_full_scan).to be false
    end

    it 'returns at most 10 results' do
      expect(analyzer.analyze.size).to be <= 10
    end

    it 'accumulates total_ms across repeated queries' do
      results = analyzer.analyze
      orders_result = results.find { |r| r.query.include?('orders') }
      expect(orders_result.total_ms).to be_within(0.5).of(10.5)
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
