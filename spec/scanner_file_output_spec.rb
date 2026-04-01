# frozen_string_literal: true

# rubocop:disable Metrics/BlockLength

require 'spec_helper'
require 'json'

RSpec.describe RailsforgeInspector::Scanner do
  let(:log_content) do
    [
      'Started GET "/orders/12345" for 127.0.0.1',
      'Processing by OrdersController#show as HTML',
      '  (2.1ms)  SELECT "orders".* FROM "orders" WHERE "orders"."id" = 12345',
      'Completed 200 OK in 1500ms (Views: 100.0ms | ActiveRecord: 400.0ms)',
      'SendEmailJob JID-abc WARN: retry count=3'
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

  it 'writes JSON and SARIF files and respects redact flag' do
    json_path = "#{Dir.tmpdir}/railsforge_test_report.json"
    sarif_path = "#{Dir.tmpdir}/railsforge_test_report.sarif.json"

    begin
      described_class.new(log_path: tmp_log).run(format: :json, write_to: json_path)
      expect(File.exist?(json_path)).to be true
      parsed = JSON.parse(File.read(json_path))
      expect(parsed).to include('slow_endpoints')

      # SARIF
      described_class.new(log_path: tmp_log).run(format: :sarif, write_to: sarif_path)
      expect(File.exist?(sarif_path)).to be true
      sar = JSON.parse(File.read(sarif_path))
      expect(sar).to include('version', 'runs')

      # Redacted JSON
      redacted_path = "#{Dir.tmpdir}/railsforge_test_report_redacted.json"
      described_class.new(log_path: tmp_log).run(format: :json, write_to: redacted_path, redact: true)
      red_str = File.read(redacted_path)
      expect(red_str).not_to include('127.0.0.1')
      expect(red_str).not_to include('12345')
    ensure
      File.unlink(json_path) if File.exist?(json_path)
      File.unlink(sarif_path) if File.exist?(sarif_path)
      File.unlink(redacted_path) if File.exist?(redacted_path)
    end
  end
end

# rubocop:enable Metrics/BlockLength
