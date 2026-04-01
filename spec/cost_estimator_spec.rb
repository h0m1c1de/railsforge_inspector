# frozen_string_literal: true

# rubocop:disable Metrics/BlockLength

require 'spec_helper'
require 'railsforge_inspector/cost_estimator'

RSpec.describe RailsforgeInspector::CostEstimator do
  let(:slow_ep_result) do
    RailsforgeInspector::Analyzers::SlowEndpointsAnalyzer::Result.new(
      endpoint: 'GET /orders', avg_ms: 2500.0, count: 100
    )
  end

  let(:n1_result) do
    RailsforgeInspector::Analyzers::NPlusOneAnalyzer::Result.new(
      location: 'UsersController#index', table: 'users', count: 20
    )
  end

  let(:retry_result) do
    RailsforgeInspector::Analyzers::JobRetryAnalyzer::Result.new(
      job_class: 'SendEmailJob', retry_count: 60
    )
  end

  let(:hotspot_result) do
    RailsforgeInspector::Analyzers::DatabaseHotspotAnalyzer::Result.new(
      query: 'SELECT * FROM "orders"', count: 1000, total_ms: 5000.0, likely_full_scan: true
    )
  end

  subject(:estimator) do
    described_class.new(
      slow_endpoints: [slow_ep_result],
      n_plus_ones: [n1_result],
      job_retries: [retry_result],
      db_hotspots: [hotspot_result]
    )
  end

  describe '#estimate' do
    it 'returns an EstimateResult' do
      expect(estimator.estimate).to be_a(RailsforgeInspector::CostEstimator::EstimateResult)
    end

    it 'low estimate is positive' do
      expect(estimator.estimate.low_usd).to be > 0
    end

    it 'high estimate is greater than or equal to low estimate' do
      result = estimator.estimate
      expect(result.high_usd).to be >= result.low_usd
    end

    it 'includes breakdown by category' do
      breakdown = estimator.estimate.breakdown
      expect(breakdown).to have_key(:slow_endpoints)
      expect(breakdown).to have_key(:n_plus_ones)
      expect(breakdown).to have_key(:job_retries)
      expect(breakdown).to have_key(:db_hotspots)
    end
  end

  context 'with no issues' do
    subject(:estimator) do
      described_class.new(
        slow_endpoints: [],
        n_plus_ones: [],
        job_retries: [],
        db_hotspots: []
      )
    end

    it 'returns zero cost' do
      result = estimator.estimate
      expect(result.low_usd).to eq(0.0)
      expect(result.high_usd).to eq(0.0)
    end
  end
end

# rubocop:enable Metrics/BlockLength
