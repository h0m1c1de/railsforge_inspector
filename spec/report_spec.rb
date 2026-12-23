# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RailsforgeInspector::Report do
  let(:analyzers) { RailsforgeInspector::Analyzers }

  def coverage(requests: 0, queries: 0, job_lines: 0)
    analyzers::CoverageAnalyzer::Result.new(requests: requests, queries: queries, job_lines: job_lines)
  end

  it 'says that nothing was checked when the file is not a known log' do
    text = described_class.new(coverage: coverage).render

    expect(text).to include('nothing was checked')
    expect(text).not_to include('No problems')
  end

  it 'says what a log without SQL could not show' do
    text = described_class.new(coverage: coverage(requests: 5, job_lines: 1)).render

    expect(text).to include('No problems passed the thresholds', 'The log has no SQL')
  end

  it 'turns every kind of finding into a line and a recommendation' do
    report = described_class.new(
      coverage: coverage(requests: 1, queries: 1, job_lines: 1),
      query_counts: [analyzers::QueryCountAnalyzer::Result.new(endpoint: 'A#b', requests: 1, avg_queries: 31.0,
                                                               max_queries: 31)],
      job_failures: [analyzers::JobFailureAnalyzer::Result.new(job_class: 'HardJob', failures: 20)]
    )

    expect(report.render).to include('A#b: average 31.0', 'HardJob: 20 failed attempts')
    expect(report.recommendations.size).to eq(2)
    expect(report.to_sarif_hash[:runs].first[:results].map { |result| result[:ruleId] })
      .to eq(%w[query_count job_failure])
  end
end
