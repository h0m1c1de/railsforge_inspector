# frozen_string_literal: true

# rubocop:disable Metrics/BlockLength

require 'spec_helper'
require 'railsforge_inspector/scanner'

RSpec.describe RailsforgeInspector::Scanner do
  let(:log_content) do
    [
      'Started GET "/orders" for 127.0.0.1',
      'Processing by OrdersController#index as HTML',
      '  (2.1ms)  SELECT "orders".* FROM "orders"',
      '  (2.1ms)  SELECT "orders".* FROM "orders"',
      '  (2.1ms)  SELECT "orders".* FROM "orders"',
      '  (2.1ms)  SELECT "orders".* FROM "orders"',
      '  (2.1ms)  SELECT "orders".* FROM "orders"',
      '  (2.1ms)  SELECT "orders".* FROM "orders"',
      'Completed 200 OK in 1500ms (Views: 100.0ms | ActiveRecord: 400.0ms)',
      'SendEmailJob JID-abc WARN: retry count=1',
      'SendEmailJob JID-abc WARN: retry count=1',
      'SendEmailJob JID-abc WARN: retry count=1',
      'SendEmailJob JID-abc WARN: retry count=1',
      'SendEmailJob JID-abc WARN: retry count=1',
      'SendEmailJob JID-abc WARN: retry count=1',
      'SendEmailJob JID-abc WARN: retry count=1',
      'SendEmailJob JID-abc WARN: retry count=1',
      'SendEmailJob JID-abc WARN: retry count=1',
      'SendEmailJob JID-abc WARN: retry count=1',
      'SendEmailJob JID-abc WARN: retry count=1'
    ].join("\n")
  end

  subject(:scanner) { described_class.new(log_path: tmp_log) }

  let(:tmp_log) do
    require 'tempfile'
    f = Tempfile.new('test_railsforge')
    f.write(log_content)
    f.close
    f.path
  end

  after { File.unlink(tmp_log) if File.exist?(tmp_log) }

  describe '#run' do
    it 'returns a non-empty report string' do
      result = scanner.run
      expect(result).to be_a(String)
      expect(result).not_to be_empty
    end

    it 'includes the report header' do
      expect(scanner.run).to include('Rails Performance Report')
    end

    it 'includes slow endpoint data' do
      expect(scanner.run).to include('/orders')
    end

    it 'includes job retry data' do
      expect(scanner.run).to include('SendEmailJob')
    end
  end

  context 'when log file does not exist' do
    subject(:scanner) { described_class.new(log_path: '/tmp/nonexistent_railsforge_log.log') }

    it 'prints a warning and returns a report' do
      expect { scanner.run }.to output(/Log file not found/).to_stderr
    end

    it 'returns a report string even without a log' do
      result = nil
      suppress_output { result = scanner.run }
      expect(result).to be_a(String)
    end
  end

  private

  def suppress_output
    original_stderr = $stderr
    $stderr = StringIO.new
    yield
  ensure
    $stderr = original_stderr
  end
end

# rubocop:enable Metrics/BlockLength
