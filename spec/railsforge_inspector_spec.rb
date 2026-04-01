# frozen_string_literal: true

require "spec_helper"

RSpec.describe RailsforgeInspector do
  describe ".configure" do
    after { described_class.reset_configuration! }

    it "yields configuration" do
      described_class.configure do |config|
        config.log_path = "log/test.log"
      end

      expect(described_class.configuration.log_path).to eq("log/test.log")
    end
  end

  describe ".configuration" do
    after { described_class.reset_configuration! }

    it "returns default log_path" do
      expect(described_class.configuration.log_path).to eq("log/production.log")
    end
  end
end
