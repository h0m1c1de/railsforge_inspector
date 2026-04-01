# frozen_string_literal: true

# rubocop:disable Metrics/BlockLength

require 'spec_helper'
require 'json'

RSpec.describe 'Structured outputs' do
  let(:log_content) do
    [
      'Started GET "/orders/12345" for 127.0.0.1',
      'Processing by OrdersController#show as HTML',
      '  (2.1ms)  SELECT "orders".* FROM "orders" WHERE "orders"."id" = 12345',
      'Completed 200 OK in 1500ms (Views: 100.0ms | ActiveRecord: 400.0ms)',
      'SendEmailJob JID-abc WARN: retry count=3',
      'User JID-uuid: 123e4567-e89b-12d3-a456-426614174000'
    ].join("\n")
  end

  let(:tmp_log) do
    require 'tempfile'
    f = Tempfile.new('test_railsforge')
    f.write(log_content)
    f.close
    f.path
  end

  after { File.unlink(tmp_log) if File.exist?(tmp_log) }

  it 'emits valid JSON with expected top-level keys' do
    json = RailsforgeInspector::Scanner.new(log_path: tmp_log).run(format: :json)
    parsed = JSON.parse(json)

    expect(parsed).to include('metadata', 'cost_estimate', 'slow_endpoints', 'n_plus_ones', 'job_retries',
                              'db_hotspots', 'recommendations')
    expect(parsed['cost_estimate']).to include('low_usd', 'high_usd', 'breakdown')
  end

  it 'emits SARIF with runs/results' do
    sarif = RailsforgeInspector::Scanner.new(log_path: tmp_log).run(format: :sarif)
    parsed = JSON.parse(sarif)

    expect(parsed).to include('version', 'runs')
    expect(parsed['runs']).to be_an(Array)
    expect(parsed['runs'].first).to include('results')
  end

  it 'redacts obvious PII when redact: true' do
    json = RailsforgeInspector::Scanner.new(log_path: tmp_log).run(format: :json, redact: true)
    JSON.parse(json)
    str = json

    # Should not contain raw IP
    expect(str).not_to include('127.0.0.1')
    # Should not contain long numeric id
    expect(str).not_to include('12345')
    # Should redact UUID-like token
    expect(str).not_to include('123e4567-e89b-12d3-a456-426614174000')
  end
end

# rubocop:enable Metrics/BlockLength
