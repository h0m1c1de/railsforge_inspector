# frozen_string_literal: true

# rubocop:disable Metrics/BlockLength

require 'spec_helper'
require 'railsforge_inspector/analyzers/job_retry_analyzer'

RSpec.describe RailsforgeInspector::Analyzers::JobRetryAnalyzer do
  subject(:analyzer) { described_class.new(log_lines, threshold: 5) }

  context 'with Sidekiq retry count log lines' do
    let(:log_lines) do
      lines = []
      12.times { lines << 'SendEmailJob JID-abc123 WARN: retry count=1' }
      3.times  { lines << 'ProcessPaymentJob JID-def456 WARN: retry count=1' }
      lines
    end

    it 'flags jobs above threshold' do
      results = analyzer.analyze
      job_classes = results.map(&:job_class)
      expect(job_classes).to include('SendEmailJob')
    end

    it 'does not flag jobs below threshold' do
      results = analyzer.analyze
      job_classes = results.map(&:job_class)
      expect(job_classes).not_to include('ProcessPaymentJob')
    end

    it 'counts total retries for each job' do
      result = analyzer.analyze.find { |r| r.job_class == 'SendEmailJob' }
      expect(result.retry_count).to eq(12)
    end

    it 'sorts by retry_count descending' do
      results = analyzer.analyze
      counts = results.map(&:retry_count)
      expect(counts).to eq(counts.sort.reverse)
    end
  end

  context 'with generic retry log lines' do
    let(:log_lines) do
      lines = []
      7.times { lines << 'Retrying ImportJob (attempt 3 of 25)' }
      lines
    end

    it 'detects generic retry pattern' do
      results = analyzer.analyze
      expect(results.map(&:job_class)).to include('ImportJob')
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
