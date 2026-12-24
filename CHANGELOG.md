# Changelog

## [0.2.0] - Unreleased

### Added

- Endpoints with many queries, read from the count that Rails 7.2 and later print at the default log level
- Failed attempts from Sidekiq (5 through 8, plain and JSON) and Active Job
- A `railsforge_inspector` command that needs no Rails app
- A note in every report about what the log could not show

### Changed

- Ruby 3.1 or later is required
- Endpoints are grouped by controller and action, and ranked by total time with the 95th percentile
- Overlapping requests are kept apart when the log has request tags
- N+1 detection compares whole queries instead of counting every query on a table
- Queries are ranked by total time instead of how often they run
- Reports hold query shapes and endpoint names, never values, so the `redact` option is gone
- A missing log, an unknown format, or a report that cannot be written is now an error
- `job_retries` is now `job_failures`, and `job_retry_threshold` is now `job_failure_threshold`

### Removed

- The monthly cost estimate, which was based on assumed traffic and prices

## [0.1.0] - 2026-04-01

- First version, with text, JSON, and SARIF reports
