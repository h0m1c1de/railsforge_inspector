# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RailsforgeInspector::Analyzers::DatabaseHotspotAnalyzer do
  def analyze(*lines)
    described_class.analyze(lines)
  end

  it 'ranks queries by total time, not by how often they run' do
    lines = Array.new(5) { |id| "  User Load (1.0ms)  SELECT * FROM \"users\" WHERE id = #{id}" }
    results = analyze(*lines, '  (90.0ms)  SELECT * FROM "orders"')

    expect(results.map(&:total_ms)).to eq([90.0, 5.0])
    expect(results.last).to have_attributes(runs: 5, avg_ms: 1.0)
  end

  it 'marks only queries that read every row' do
    results = analyze('  (3.0ms)  SELECT * FROM "orders"', '  (2.0ms)  SELECT * FROM "users" LIMIT 5',
                      '  (1.0ms)  UPDATE "users" SET "a" = 1')

    expect(results.map(&:reads_all_rows)).to eq([true, false, false])
  end

  it 'returns nothing for an empty log' do
    expect(analyze).to be_empty
  end
end
