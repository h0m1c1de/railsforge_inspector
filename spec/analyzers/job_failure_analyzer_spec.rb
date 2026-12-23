# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RailsforgeInspector::Analyzers::JobFailureAnalyzer do
  def analyze(lines, threshold: 1)
    described_class.analyze(lines, threshold: threshold).map(&:to_h)
  end

  {
    'Sidekiq 8' => "\e[1;34mINFO \e[0m 2026-01-01T00:00:00Z pid=1 tid=a jid=b class=Billing::Charge elapsed=0.1: fail",
    'Sidekiq 6 and 7' => '2026-01-01T00:00:00.000Z pid=1 tid=a class=Billing::Charge jid=b elapsed=0.1 INFO: fail',
    'Sidekiq JSON' => '{"ts":"x","lvl":"INFO","msg":"fail","ctx":{"jid":"b","class":"Billing::Charge","elapsed":0.1}}',
    'Sidekiq 5' => '2018-01-01T00:00:00.000Z 1 TID-a Billing::Charge JID-b INFO: fail: 0.1 sec',
    'Active Job errors' => 'Error performing Billing::Charge (Job ID: b) from Async(default) in 3ms: Oops (no):',
    'Active Job retries' => 'Retrying Billing::Charge (Job ID: b) after 3 attempts in 5 seconds.'
  }.each do |source, line|
    it "counts failures from #{source}" do
      expect(analyze([line])).to eq([{ job_class: 'Billing::Charge', failures: 1 }])
    end
  end

  it 'does not count one failure twice when Sidekiq and Active Job both log it' do
    lines = ['pid=1 tid=a class=Charge jid=b elapsed=0.1 INFO: fail', 'Error performing Charge (Job ID: b) from S(d)']

    expect(analyze(lines)).to eq([{ job_class: 'Charge', failures: 1 }])
  end

  it 'ignores finished jobs and jobs below the threshold' do
    expect(analyze(['pid=1 tid=a class=Charge jid=b elapsed=0.1 INFO: done'])).to be_empty
    expect(analyze(['pid=1 tid=a class=Charge jid=b elapsed=0.1 INFO: fail'], threshold: 2)).to be_empty
  end
end
