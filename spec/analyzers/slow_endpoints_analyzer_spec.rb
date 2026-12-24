# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RailsforgeInspector::Analyzers::SlowEndpointsAnalyzer do
  def request(action, duration, path: '/x')
    ["Started GET \"#{path}\" for 127.0.0.1", "Processing by #{action} as HTML", "Completed 200 OK in #{duration}ms"]
  end

  def analyze(lines, threshold: 1000)
    described_class.analyze(lines, threshold: threshold)
  end

  it 'groups requests for different records under one endpoint' do
    lines = (1..3).flat_map { |id| request('OrdersController#show', 1100, path: "/orders/#{id}") }

    expect(analyze(lines).map(&:to_h))
      .to eq([{ endpoint: 'OrdersController#show', requests: 3, avg_ms: 1100.0, p95_ms: 1100.0, total_ms: 3300.0 }])
  end

  it 'ranks by total time rather than by the slowest request' do
    lines = request('ReportsController#show', 5000) + (request('OrdersController#index', 1200) * 10)

    expect(analyze(lines).map(&:endpoint)).to eq(%w[OrdersController#index ReportsController#show])
  end

  it 'reports an endpoint that is slow only at the 95th percentile' do
    lines = (request('A#b', 10) * 9) + request('A#b', 3000)

    expect(analyze(lines).first).to have_attributes(p95_ms: 3000.0, avg_ms: 309.0)
  end

  it 'ignores fast endpoints and empty logs' do
    expect(analyze(request('A#b', 20))).to be_empty
    expect(analyze([])).to be_empty
  end

  it 'reads lograge lines' do
    line = 'method=GET path=/orders/7 controller=OrdersController action=show status=200 duration=1500.5 db=1'

    expect(analyze([line]).first).to have_attributes(endpoint: 'OrdersController#show', p95_ms: 1500.5)
  end
end
