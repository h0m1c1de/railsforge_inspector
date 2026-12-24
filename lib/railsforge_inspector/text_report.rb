# frozen_string_literal: true

module RailsforgeInspector
  # Renders a report for the terminal.
  class TextReport
    def initialize(report)
      @report = report
    end

    def render
      blocks = [header, *sections]
      blocks << 'No problems passed the thresholds in the parts that were checked.' if nothing_found?
      blocks << list('Recommendations', @report.recommendations)
      blocks << list('Limits of this report', @report.notes)
      "#{blocks.compact.join("\n\n")}\n"
    end

    private

    def header
      coverage = @report.coverage
      "#{Report::TITLE}\n#{'=' * Report::TITLE.length}\n" \
        "Read #{plural(coverage.requests,
                       'request')}, #{coverage.queries} SQL lines, and #{coverage.job_lines} job lines."
    end

    def nothing_found?
      !@report.coverage.empty? && sections.compact.empty?
    end

    def sections
      [slow_endpoints, query_counts, n_plus_ones, db_hotspots, job_failures]
    end

    def slow_endpoints
      list('Slow endpoints, by total time', @report.slow_endpoints.map do |slow|
        "#{slow.endpoint}: 95th percentile #{ms(slow.p95_ms)}, average #{ms(slow.avg_ms)}, " \
          "#{plural(slow.requests, 'request')}"
      end)
    end

    def query_counts
      list('Endpoints with many queries', @report.query_counts.map do |many|
        "#{many.endpoint}: average #{many.avg_queries}, highest #{many.max_queries}, " \
          "#{plural(many.requests, 'request')}"
      end)
    end

    def n_plus_ones
      list('Repeated queries (N+1)', @report.n_plus_ones.map do |found|
        "#{found.location}: #{found.repeats} times in one request, seen in " \
          "#{plural(found.requests, 'request')}\n    #{found.query}"
      end)
    end

    def db_hotspots
      list('Queries, by total time', @report.db_hotspots.map do |spot|
        flag = ', reads every row' if spot.reads_all_rows
        "#{ms(spot.total_ms)} total, #{plural(spot.runs, 'run')}, average #{ms(spot.avg_ms)}#{flag}\n    #{spot.query}"
      end)
    end

    def job_failures
      list('Failing jobs', @report.job_failures.map { |job| "#{job.job_class}: #{job.failures} failed attempts" })
    end

    def list(title, items)
      return if items.empty?

      [title, *items.map { |item| "  * #{item}" }].join("\n")
    end

    def plural(count, noun)
      "#{count} #{noun}#{'s' unless count == 1}"
    end

    def ms(value)
      value >= 1000 ? format('%.2f s', value / 1000.0) : format('%.1f ms', value)
    end
  end
end
