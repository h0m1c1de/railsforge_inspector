# railsforge_inspector

Reads a Rails or Sidekiq log and reports slow endpoints, repeated queries, and failing jobs. It works on a log file you already have. Nothing runs inside your production app, and nothing is sent anywhere.

It is also the first step of a [RailsForge](https://railsforge.ai) performance review: run it, read the report, and send it with your request.

## Install

Needs Ruby 3.1 or later.

```bash
gem install railsforge_inspector
```

## Use

```bash
railsforge_inspector log/production.log
railsforge_inspector log/production.log --output report.txt
railsforge_inspector log/sidekiq.log --format json
```

Formats are `text` (default), `json`, and `sarif`. The JSON report follows [schema/report.schema.json](https://github.com/h0m1c1de/railsforge_inspector/blob/main/schema/report.schema.json).

Inside a Rails app that has the gem in its Gemfile:

```bash
bin/rails "railsforge:scan[log/production.log,json,reports/report.json]"
```

From Ruby:

```ruby
require "railsforge_inspector"

puts RailsforgeInspector::Scanner.new(log_path: "log/production.log").run
```

## What it finds

| Finding | Rule | Log it needs |
| --- | --- | --- |
| Slow endpoints | 95th percentile of 1,000 ms or more, ranked by total time | Rails at `info`, or lograge |
| Endpoints with many queries | 20 or more queries in one request | Rails 7.2 or later at `info`, or any version at `debug` |
| Repeated queries (N+1) | The same query more than 5 times in one request | Rails at `debug` |
| Queries by total time | The 10 most expensive | Rails at `debug` |
| Failing jobs | 10 or more failed attempts | Sidekiq 5 to 8, or Active Job |

Production apps usually log at `info`, which has no SQL. The report says so when that limits what it could check. To see single queries, scan a development or staging log instead of raising the level in production.

## What is in a report

Reports hold controller and action names, query shapes such as `SELECT * FROM "users" WHERE "email" = ?`, job class names, and timings. Query values, parameters, IP addresses, and error messages are left out. When a request has no controller in the log, only the first part of its path is kept.

Table, column, and class names do appear. Read the report before you share it.

## Limits

- Without request tags, lines from overlapping requests can be mixed up. Set `config.log_tags = [:request_id]` to avoid this.
- Lograge is read in its default `key=value` format, not JSON. Lograge does not print a query count.
- SQL is read one line at a time, so a query written over several lines is cut at the first.
- A log with SQL takes roughly three minutes per gigabyte. The file is streamed, so memory use stays low.

## Settings

```ruby
RailsforgeInspector.configure do |config|
  config.log_path = "log/production.log"
  config.slow_endpoint_threshold_ms = 1000
  config.query_count_threshold = 20
  config.n_plus_one_threshold = 5
  config.job_failure_threshold = 10
end
```

## Develop

```bash
bundle install
bundle exec rspec
bundle exec rubocop
```

`bin/setup-hooks` turns on an optional hook that runs RuboCop before each commit.

### Release

Update `lib/railsforge_inspector/version.rb` and the changelog, merge to `main`, then push a tag that matches the version, such as `v0.2.0`. The release workflow runs the specs and publishes the gem to RubyGems.

## License

[MIT](https://github.com/h0m1c1de/railsforge_inspector/blob/main/LICENSE)
