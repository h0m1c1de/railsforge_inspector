# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RailsforgeInspector::Analyzers::QueryCountAnalyzer do
  def request(queries)
    ['Started GET "/orders" for 127.0.0.1', 'Processing by OrdersController#index as HTML',
     "Completed 200 OK in 9ms (ActiveRecord: 1.0ms (#{queries} queries, 0 cached))"]
  end

  it 'finds endpoints with many queries in a log that has no SQL' do
    results = described_class.analyze(request(31) + request(11), threshold: 20)

    expect(results.map(&:to_h))
      .to eq([{ endpoint: 'OrdersController#index', requests: 2, avg_queries: 21.0, max_queries: 31 }])
  end

  it 'ignores endpoints below the threshold' do
    expect(described_class.analyze(request(3), threshold: 20)).to be_empty
  end
end
