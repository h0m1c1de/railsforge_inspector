# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RailsforgeInspector::Analyzers::NPlusOneAnalyzer do
  def request(*queries)
    ['Started GET "/orders" for 127.0.0.1', 'Processing by OrdersController#index as HTML',
     *queries.map { |sql| "  Item Load (1.2ms)  #{sql}" }, 'Completed 200 OK in 500ms']
  end

  def item_queries(count)
    Array.new(count) { |id| "SELECT * FROM \"items\" WHERE \"items\".\"order_id\" = #{id}" }
  end

  def analyze(lines)
    described_class.analyze(lines, threshold: 3)
  end

  it 'reports the repeats per request and how many requests had them' do
    results = analyze(request(*item_queries(8)) + request(*item_queries(5)))

    expect(results.size).to eq(1)
    expect(results.first).to have_attributes(location: 'OrdersController#index', table: 'items', repeats: 8,
                                             requests: 2)
  end

  it 'ignores different queries on the same table' do
    queries = %w[a b c d e].map { |column| "SELECT #{column} FROM \"items\"" }

    expect(analyze(request(*queries))).to be_empty
  end

  it 'ignores repeats up to the threshold' do
    expect(analyze(request(*item_queries(3)))).to be_empty
  end
end
