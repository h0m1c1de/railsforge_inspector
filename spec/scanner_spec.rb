# frozen_string_literal: true

require 'spec_helper'
require 'json'
require 'open3'
require 'tmpdir'

RSpec.describe RailsforgeInspector::Scanner do
  around { |example| Dir.mktmpdir { |dir| (@dir = dir) && example.run } }

  let(:log_path) { File.join(@dir, 'production.log') }

  before do
    File.write(log_path, <<~LOG)
      Started GET "/users/bob@example.com/orders/98765" for 203.0.113.9 at 2026-01-01
      Processing by OrdersController#show as HTML
        Parameters: {"token"=>"hunter2"}
        User Load (0.2ms)  SELECT "users".* FROM "users" WHERE "users"."email" = $1  [["email", "bob@example.com"]]
        Order Load (0.2ms)  SELECT "orders".* FROM "orders" WHERE "orders"."note" = 'hunter2'
      Completed 200 OK in 1500ms (Views: 100.0ms | ActiveRecord: 400.0ms)
      Started GET "/bob@example.com" for 203.0.113.9 at 2026-01-01
      Completed 200 OK in 1500ms
    LOG
  end

  %i[text json sarif].each do |format|
    it "leaves customer data out of the #{format} report" do
      report = described_class.new(log_path: log_path).run(format: format)

      expect(report).to include('OrdersController#show', 'orders')
      expect(report).not_to match(/bob|example\.com|98765|203\.0|hunter2/)
    end
  end

  it 'matches the keys that the JSON schema requires' do
    report = JSON.parse(described_class.new(log_path: log_path).run(format: :json))
    schema = JSON.parse(File.read(File.expand_path('../schema/report.schema.json', __dir__)))

    expect(report.keys).to match_array(schema['required'])
    expect(report['slow_endpoints'].first.keys)
      .to match_array(schema.dig('properties', 'slow_endpoints', 'items', 'required'))
  end

  it 'writes the report and creates the folder for it' do
    path = File.join(@dir, 'reports', 'report.txt')
    report = described_class.new(log_path: log_path).run(write_to: path)

    expect(File.read(path)).to eq(report)
  end

  it 'raises when the log is missing' do
    expect { described_class.new(log_path: File.join(@dir, 'nope.log')).run }
      .to raise_error(RailsforgeInspector::Error, /Cannot read the log file/)
  end

  it 'raises on an unknown format' do
    expect { described_class.new(log_path: log_path).run(format: :pdf) }
      .to raise_error(RailsforgeInspector::Error, /Unknown format/)
  end

  describe 'the command line' do
    def command(*args)
      root = File.expand_path('..', __dir__)
      Open3.capture3(RbConfig.ruby, "-I#{root}/lib", "#{root}/exe/railsforge_inspector", *args)
    end

    it 'prints the report' do
      out, _err, status = command(log_path)

      expect(status).to be_success
      expect(out).to include('OrdersController#show')
    end

    it 'fails when the log is missing' do
      _out, err, status = command(File.join(@dir, 'nope.log'))

      expect(status).not_to be_success
      expect(err).to include('Cannot read the log file')
    end
  end
end
