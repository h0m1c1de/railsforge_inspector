# railsforge_inspector

Lightweight log-driven scanner for common Rails performance issues

railsforge_inspector analyzes Rails logs (or lograge-style lines) to detect slow
endpoints, likely N+1 query patterns, background job retries, and frequent SQL
hotspots. It also produces a conservative monthly cost-waste estimate and a
human-readable report with remediation suggestions.

## Table of contents

- Features
- Installation
- Usage
	- Rake task
	- Programmatic
	- Rails integration
- Configuration
- Analyzers (what they detect and limitations)
- Cost estimation
- Development & tests
- Extending and Pro ideas

## Features

- Slow Endpoints: finds the top 10 endpoints by average response time using
	standard Rails `Started/Processing/Completed` lines or `lograge`-style
	`method=... path=... duration=...` entries.
- N+1 Detection: scans each request block for repeated `SELECT ... FROM <table>`
	patterns and flags tables that exceed the configured repetition threshold.
- Job Retry Detection: finds frequent job retry log lines (Sidekiq-style and
	generic retry messages) and reports classes with high retry counts.
- Database Hotspots: aggregates SQL query frequency and duration, and flags
	likely full-table scans (simple heuristic: SELECT without WHERE/LIMIT/JOIN).
- Cost Estimation: returns a conservative low/high monthly waste estimate with
	a breakdown by category (slow endpoints, N+1s, job retries, DB hotspots).
- CLI / Rake: a `railsforge:scan` rake task is provided to run a scan from your
	Rails app environment.

## Installation

Add to your Gemfile:

```ruby
gem "railsforge_inspector"
```

Then run:

```bash
bundle install
```

## Usage

Rake task (from a Rails app):

```bash
# Default (uses configured log path, default: log/production.log)
rails railsforge:scan

# Provide a custom log path
rails railsforge:scan[/path/to/production.log]

Rake CLI arguments

- `log_path` — optional path to your log file (defaults to `config.log_path` / `log/production.log`).
- `format` — one of `text`, `json`, or `sarif`. When omitted, default is `text`.
- `output` — optional path to write the report. When provided, the task writes the report to the file and prints the file path.
- `redact` — optional, `true` or `false`. When `true` obvious PII (IPs, large numeric IDs, quoted strings, UUID-like tokens) are redacted in file outputs.

Example (POSIX shell; pass CSV-style args inside the single square-brackets):

```bash
# write JSON to reports/report.json
rails railsforge:scan[log/production.log,json,reports/report.json]

# write redacted SARIF (use quoting to avoid shell interpretation)
rails railsforge:scan[log/production.log,sarif,reports/report.sarif.json,true]
```
```

Programmatic (standalone or in scripts):

```ruby
require "railsforge_inspector"

# Default text report (prints to stdout)
report = RailsforgeInspector::Scanner.new(log_path: "/path/to/logfile.log").run
puts report

# JSON string (in-memory)
json = RailsforgeInspector::Scanner.new(log_path: "/path/to/logfile.log").run(format: :json)
puts json

# Write JSON to disk
RailsforgeInspector::Scanner.new(log_path: "/path/to/logfile.log").run(format: :json, write_to: "reports/report.json")

# SARIF output for CI/annotation
RailsforgeInspector::Scanner.new(log_path: "/path/to/logfile.log").run(format: :sarif, write_to: "reports/report.sarif.json")

# Redacted JSON (PII removed) written to disk
RailsforgeInspector::Scanner.new(log_path: "/path/to/logfile.log").run(format: :json, write_to: "reports/report_redacted.json", redact: true)
```

Rails integration: when the gem is loaded in a Rails app the Railtie will
auto-load the rake task. To configure, create an initializer (see below).

## Configuration

Create `config/initializers/railsforge_inspector.rb` in your app:

```ruby
RailsforgeInspector.configure do |config|
	# Path to the log file the scanner should read
	config.log_path = "log/production.log"

	# Thresholds (defaults shown)
	config.slow_endpoint_threshold_ms = 1000
	config.n_plus_one_threshold = 5
	config.job_retry_threshold = 10
end
```

Defaults are defined in `RailsforgeInspector::Configuration`.

## Analyzers — what they look for and limitations

1) Slow Endpoints

- Source files: the analyzer implementation parses Rails `Started` /
	`Processing` / `Completed` lines and lograge-style `method=... path=...`
	`duration=...` lines.
- Output: returns up to 10 `Result` objects with `endpoint`, `avg_ms`, and
	`count`.
- Limitations: it uses average latency (no p95/p99), and it depends on
	presence of matching log lines. If your logging format differs, results may
	be incomplete.

2) N+1 Detection

- Algorithm: splits the log into request blocks (by `Started ...`) and counts
	repeated `SELECT ... FROM <table>` occurrences per request. If a table is
	queried more than the configured threshold, it's reported as an N+1
	candidate.
- Limitations: this is a heuristic: complex query patterns, prepared
	statements, or differently formatted logs can reduce accuracy. It reports
	the controller action when available, otherwise the request path.

3) Job Retry Detection

- Algorithm: matches Sidekiq-style `retry count` messages and generic retry
	messages, aggregates counts per job class, and reports those above the
	`job_retry_threshold`.
- Limitations: it counts retry log occurrences rather than reconstructing a
	job lifecycle. It may overcount or undercount depending on the exact log
	messages emitted by your background processor.

4) Database Hotspots

- Algorithm: finds SQL lines matching the Rails SQL pattern, normalizes them
	for frequency aggregation, accumulates `count` and `total_ms`, and flags
	likely-full-table scans using a simple heuristic (no WHERE/LIMIT/JOIN).
- Limitations: full EXPLAIN plan analysis is not performed. Normalization is a
	best-effort string transform and may collapse distinct queries in edge
	cases.

## Cost estimation

Cost estimates are intentionally conservative heuristics implemented in
`RailsforgeInspector::CostEstimator`. The estimator returns an
`EstimateResult` struct containing `low_usd`, `high_usd`, and a `breakdown`
hash per category. These are order-of-magnitude estimates only — they do not
plug into cloud provider billing APIs and assume baseline constants (CPU,
worker, DB hourly rates) defined in the estimator.

## Interpreting the report

- The CLI prints a human-readable report with:
	- Estimated monthly waste range
	- Top issues grouped by type
	- Recommendations (e.g. add eager loading, add indexes)
- Use the recommendations as pointers — verify with code review, tests, or an
	EXPLAIN plan before applying DB changes.

## Development & tests

Run the test suite with:

```bash
bundle install
bundle exec rspec
```

Run coverage report

```bash
# install dev deps if needed
bundle install

# run coverage (writes coverage/index.html)
bundle exec rake coverage:run

# alternatively
COVERAGE=true bundle exec rspec
```

## Git hooks (optional)

This repository provides an optional repository-managed pre-commit hook that
automatically runs `rubocop` with auto-correct and stages any changes it
makes. The hook will then stop the commit so you can review and commit the
fixes yourself.

Enable the hook locally with:

```bash
# configure your repository to use the .githooks folder
bin/setup-hooks

# now regular commits will run the hook
git add -A
git commit -m "..."
```

Behavior:

- The hook runs `bundle exec rubocop -A` to attempt to auto-fix style issues.
- Any modified files are staged automatically.
- If the hook staged changes, it exits non-zero and prints the changed files so
	you can review them and run `git commit` again once satisfied.

To disable the repository-managed hooks later, run:

```bash
git config --unset core.hooksPath
```


Project entrypoints and important files:

- Scanner orchestration: [lib/railsforge_inspector/scanner.rb](lib/railsforge_inspector/scanner.rb)
- Report formatting: [lib/railsforge_inspector/report.rb](lib/railsforge_inspector/report.rb)
- Cost estimator: [lib/railsforge_inspector/cost_estimator.rb](lib/railsforge_inspector/cost_estimator.rb)
- Analyzers: [lib/railsforge_inspector/analyzers](lib/railsforge_inspector/analyzers)

## Commercial / Pro

An optional commercial `railsforge_inspector_pro` package is available that
adds advanced capabilities such as historical snapshots, deploy regression
detection, EXPLAIN-driven index suggestions, and prioritized remediation
scoring. If you're interested in purchasing or evaluating the Pro offering,
please open an issue on the repository or contact sales at
`sales@railsforge.ai` and include your organization name and use
case. We will follow up with licensing options and setup guidance.

## Contributing

Bug reports, issues and PRs are welcome. Follow existing code style and run
the test suite before submitting changes.

## License

MIT

## About

Built by a Rails developer with 15+ years of production experience.
59 tests. 4 tools. 3 introspectors. Zero config.
MIT licensed.


If this gem saves you time, consider sponsoring the project.
