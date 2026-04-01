# frozen_string_literal: true

# rubocop:disable Metrics/BlockLength

require 'spec_helper'

RSpec.describe RailsforgeInspector::Report do
  let(:slow_ep1) do
    RailsforgeInspector::Analyzers::SlowEndpointsAnalyzer::Result.new(
      endpoint: 'GET /orders', avg_ms: 3500.0, count: 10
    )
  end

  let(:slow_ep2) do
    RailsforgeInspector::Analyzers::SlowEndpointsAnalyzer::Result.new(
      endpoint: 'GET /users', avg_ms: 500.0, count: 5
    )
  end

  let(:n1) do
    RailsforgeInspector::Analyzers::NPlusOneAnalyzer::Result.new(
      location: 'UsersController#index', table: 'users', count: 20
    )
  end

  let(:retry_job) do
    RailsforgeInspector::Analyzers::JobRetryAnalyzer::Result.new(
      job_class: 'SendEmailJob', retry_count: 60
    )
  end

  let(:hotspot_full) do
    RailsforgeInspector::Analyzers::DatabaseHotspotAnalyzer::Result.new(
      query: 'SELECT * FROM "orders"', count: 200, total_ms: 1000.0, likely_full_scan: true
    )
  end

  let(:hotspot_where) do
    # use a longer numeric id so redaction rules will remove it
    RailsforgeInspector::Analyzers::DatabaseHotspotAnalyzer::Result.new(
      query: 'SELECT * FROM "users" WHERE id = 12345', count: 3, total_ms: 10.0, likely_full_scan: false
    )
  end

  let(:cost_estimate) do
    RailsforgeInspector::CostEstimator::EstimateResult.new(low_usd: 100.0, high_usd: 300.0, breakdown: {})
  end

  subject(:report) do
    described_class.new(
      slow_endpoints: [slow_ep1, slow_ep2],
      n_plus_ones: [n1],
      job_retries: [retry_job],
      db_hotspots: [hotspot_full, hotspot_where],
      cost_estimate: cost_estimate
    )
  end

  it 'produces a text report containing key sections' do
    out = report.render
    expect(out).to include('Rails Performance Report')
    expect(out).to include('Estimated Waste')
    expect(out).to match(/Slow Endpoints/)
    expect(out).to match(/N\+1 Queries/)
    expect(out).to match(/DB Hotspots/)
  end

  it 'produces a redacted text report' do
    redacted = report.render_redacted
    # ensure obvious PII is redacted
    expect(redacted).not_to include('127.0.0.1')
    expect(redacted).to include('[REDACTED_ID]')
  end

  it 'exports a serializable hash and SARIF' do
    h = report.to_h
    expect(h[:slow_endpoints].size).to eq(2)

    sarif = report.to_sarif_hash
    expect(sarif[:version]).to eq('2.1.0')
    expect(sarif[:runs].first[:results]).to be_an(Array)
  end

  it 'redacts in to_h and SARIF when requested' do
    j = report.to_h(redact: true)
    # long numeric id should be redacted
    expect(j[:db_hotspots].any? { |hs| hs[:query].include?('12345') }).to be false

    s = report.to_sarif_hash(redact: true)
    serialized = s.to_s
    expect(serialized).not_to include('12345')
  end
end

# rubocop:enable Metrics/BlockLength
