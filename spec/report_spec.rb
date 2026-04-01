# frozen_string_literal: true

# rubocop:disable Metrics/BlockLength

require 'spec_helper'
require 'railsforge_inspector/report'

RSpec.describe RailsforgeInspector::Report do
  let(:slow_ep) do
    RailsforgeInspector::Analyzers::SlowEndpointsAnalyzer::Result.new(
      endpoint: 'GET /orders', avg_ms: 1800.0, count: 50
    )
  end

  let(:n1) do
    RailsforgeInspector::Analyzers::NPlusOneAnalyzer::Result.new(
      location: 'UsersController#index', table: 'users', count: 12
    )
  end

  let(:retry_job) do
    RailsforgeInspector::Analyzers::JobRetryAnalyzer::Result.new(
      job_class: 'SendEmailJob', retry_count: 42
    )
  end

  let(:hotspot) do
    RailsforgeInspector::Analyzers::DatabaseHotspotAnalyzer::Result.new(
      query: 'SELECT * FROM "orders"', count: 200, total_ms: 1000.0, likely_full_scan: true
    )
  end

  let(:cost_estimate) do
    RailsforgeInspector::CostEstimator::EstimateResult.new(
      low_usd: 500.0, high_usd: 1200.0, breakdown: {}
    )
  end

  subject(:report) do
    described_class.new(
      slow_endpoints: [slow_ep],
      n_plus_ones: [n1],
      job_retries: [retry_job],
      db_hotspots: [hotspot],
      cost_estimate: cost_estimate
    )
  end

  describe '#render' do
    it 'includes the report header' do
      expect(report.render).to include('Rails Performance Report')
    end

    it 'includes cost estimate' do
      expect(report.render).to include('$500')
      expect(report.render).to include('$1200')
    end

    it 'includes slow endpoint info' do
      expect(report.render).to include('GET /orders')
    end

    it 'includes N+1 findings' do
      expect(report.render).to include('UsersController#index')
    end

    it 'includes job retry info' do
      expect(report.render).to include('SendEmailJob')
    end

    it 'includes DB hotspot info' do
      expect(report.render).to include('orders')
    end

    it 'includes recommendations section' do
      expect(report.render).to include('Recommendations:')
    end

    it 'recommends eager loading for N+1' do
      expect(report.render).to match(/eager loading.*UsersController#index/i)
    end

    it 'recommends fixing retry logic' do
      expect(report.render).to match(/SendEmailJob/)
    end

    it 'recommends adding indexes for full table scans' do
      expect(report.render).to match(/indexes.*orders/i)
    end
  end

  context 'with no issues' do
    subject(:report) do
      cost_zero = RailsforgeInspector::CostEstimator::EstimateResult.new(
        low_usd: 0.0, high_usd: 0.0, breakdown: {}
      )
      described_class.new(
        slow_endpoints: [],
        n_plus_ones: [],
        job_retries: [],
        db_hotspots: [],
        cost_estimate: cost_zero
      )
    end

    it 'indicates no issues' do
      expect(report.render).to include('$0')
    end

    it 'provides a no-issue recommendation' do
      expect(report.render).to include('No critical issues')
    end
  end
end

# rubocop:enable Metrics/BlockLength
