# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RailsforgeInspector::RequestLog do
  let(:recorder) do
    Class.new(RailsforgeInspector::Analyzers::Base) do
      attr_reader :requests, :queries

      def initialize
        super
        @requests = []
        @queries = []
      end

      def on_request(request)
        @requests << request
      end

      def on_query(query)
        @queries << query
      end
    end.new
  end

  def requests(*lines)
    described_class.new(lines).read([recorder])
    recorder.requests
  end

  it 'reads the query count that Rails 7.2 prints at the info level, without cached queries' do
    request = requests(
      'Started GET "/orders" for 127.0.0.1',
      'Processing by OrdersController#index as HTML',
      'Completed 200 OK in 22ms (Views: 0.2ms | ActiveRecord: 1.1ms (31 queries, 4 cached) | GC: 0.0ms)'
    ).first

    expect(request).to have_attributes(endpoint: 'OrdersController#index', duration_ms: 22.0, queries: 27)
  end

  it 'keeps overlapping requests apart when the log is tagged' do
    found = requests(
      '[aaa] Started GET "/slow" for 127.0.0.1',
      '[bbb] Started GET "/fast" for 127.0.0.1',
      '[aaa] Processing by SlowController#show as HTML',
      '[bbb] Processing by FastController#show as HTML',
      '[bbb] Completed 200 OK in 5ms',
      '[aaa] Completed 200 OK in 900ms'
    )

    expect(found.map { |request| [request.endpoint, request.duration_ms] })
      .to contain_exactly(['SlowController#show', 900.0], ['FastController#show', 5.0])
  end

  it 'keeps indented SQL lines with their tagged request' do
    found = requests('[aaa] Started GET "/a" for 127.0.0.1',
                     '[aaa]   User Load (0.2ms)  SELECT * FROM "users"',
                     '[aaa] Completed 200 OK in 5ms')

    expect(found.first.shapes).to eq('SELECT * FROM "users"' => 1)
  end

  it "reads lines that carry Ruby's logger prefix" do
    prefix = 'I, [2026-01-01T00:00:00.000000 #42]  INFO -- : [aaa] '
    found = requests("#{prefix}Started GET \"/orders\" for 127.0.0.1",
                     "#{prefix}Processing by OrdersController#index as HTML",
                     "#{prefix}Completed 200 OK in 7ms")

    expect(found.first).to have_attributes(endpoint: 'OrdersController#index', duration_ms: 7.0)
  end

  it 'survives bytes that are not valid UTF-8' do
    expect { requests("Started GET \"/caf\xE9\" for 127.0.0.1", 'Completed 200 OK in 5ms') }.not_to raise_error
  end

  it 'keeps only the first path segment when the controller is unknown' do
    found = requests('Started GET "/users/bob@example.com/orders?token=abc" for 127.0.0.1',
                     'Started GET "/bob@example.com" for 127.0.0.1')

    expect(found.map(&:endpoint)).to eq(['GET /users/...', 'GET /:id'])
  end

  it 'does not count queries served by the query cache' do
    found = requests('Started GET "/a" for 127.0.0.1',
                     '  User Load (0.2ms)  SELECT * FROM "users"',
                     '  CACHE User Load (0.0ms)  SELECT * FROM "users"',
                     'Completed 200 OK in 5ms')

    expect(found.first.queries).to eq(1)
  end

  it 'reads SQL lines that carry terminal colors' do
    line = "  \e[1m\e[36mUser Load (0.4ms)\e[0m  \e[1m\e[34mSELECT * FROM \"users\"\e[0m"
    requests(line)

    expect(recorder.queries.first).to have_attributes(shape: 'SELECT * FROM "users"', duration_ms: 0.4)
  end
end
