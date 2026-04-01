# frozen_string_literal: true

# rubocop:disable Metrics/BlockLength

require 'spec_helper'
require 'railsforge_inspector/analyzers/n_plus_one_analyzer'

RSpec.describe RailsforgeInspector::Analyzers::NPlusOneAnalyzer do
  subject(:analyzer) { described_class.new(log_lines, threshold: 3) }

  context 'with repeated SELECT queries in a request' do
    let(:log_lines) do
      lines = ['Started GET "/users" for 127.0.0.1']
      lines << 'Processing by UsersController#index as HTML'
      8.times { lines << '  User Load (1.2ms)  SELECT "users".* FROM "users" WHERE "users"."id" = 42' }
      lines << 'Completed 200 OK in 500ms'
      lines
    end

    it 'detects the N+1 pattern' do
      results = analyzer.analyze
      expect(results).not_to be_empty
    end

    it 'identifies the correct location' do
      result = analyzer.analyze.first
      expect(result.location).to eq('UsersController#index')
    end

    it 'identifies the correct table' do
      result = analyzer.analyze.first
      expect(result.table).to eq('users')
    end

    it 'reports the correct count' do
      result = analyzer.analyze.first
      expect(result.count).to eq(8)
    end
  end

  context 'when queries are below threshold' do
    let(:log_lines) do
      lines = ['Started GET "/users" for 127.0.0.1']
      lines << 'Processing by UsersController#index as HTML'
      2.times { lines << '  User Load (1.2ms)  SELECT "users".* FROM "users" WHERE id = 1' }
      lines << 'Completed 200 OK in 200ms'
      lines
    end

    it 'returns no findings' do
      expect(analyzer.analyze).to be_empty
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
