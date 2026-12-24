# frozen_string_literal: true

require 'railsforge_inspector/sql_shape'

module RailsforgeInspector
  # Turns raw log lines into requests and SQL queries. Understands the default
  # Rails format, tagged logs, Ruby's own logger prefix, and lograge key=value.
  class RequestLog
    Query = Struct.new(:shape, :duration_ms, keyword_init: true)

    # One request. `query_count` leaves out queries served by the query cache.
    Request = Struct.new(:verb, :path, :controller_action, :duration_ms, :query_count, :shapes,
                         keyword_init: true) do
      # Only the first path segment is kept, because later ones often hold ids,
      # email addresses, or names.
      def endpoint
        controller_action || "#{verb} #{path_group}"
      end

      def queries
        query_count || shapes.values.sum
      end

      private

      def path_group
        first, *rest = path.to_s.split('?').first.to_s.split('/').reject(&:empty?)
        return '/' if first.nil?

        "/#{first.match?(/\A[a-z_-]+\z/i) ? first : ':id'}#{'/...' if rest.any?}"
      end
    end

    ANSI = /\e\[[\d;]*m/.freeze
    LOGGER_PREFIX = /\A[A-Z], \[\S+ #(\d+)\]\s+[A-Z]+ -- [^:]*: /.freeze
    TAGS = /\A(?:\[[^\]]*\]\s*)+/.freeze
    STARTED = /Started ([A-Z]+) "([^"]*)"/.freeze
    PROCESSING = /Processing by (\S+#\S+) as/.freeze
    COMPLETED = /Completed \d{3}\b.*? in (\d+(?:\.\d+)?)ms/.freeze
    QUERY_COUNT = /\((\d+) quer(?:y|ies), (\d+) cached\)/.freeze
    SQL = /\A[^()"]{0,100}\((\d+(?:\.\d+)?)ms\)\s+((?:SELECT|INSERT|UPDATE|DELETE|WITH)\b.*)/im.freeze
    CACHED = /\ACACHE\b/.freeze
    LOGRAGE = /\bmethod=(\S+) path=(\S+) .*?\bduration=(\d+(?:\.\d+)?)/.freeze
    # Requests that never log a Completed line are let go after this many.
    MAX_OPEN = 5_000

    def initialize(lines)
      @lines = lines
      @open = {}
    end

    # Reads the log once and tells every analyzer about each line, query, and
    # finished request.
    def read(analyzers)
      @analyzers = analyzers
      @lines.each { |raw| process(*split(raw)) }
      @open.each_value { |request| publish(:on_request, request) }
    end

    private

    def publish(hook, item)
      @analyzers.each { |analyzer| analyzer.public_send(hook, item) }
    end

    # Returns the text that identifies the request, then the message itself.
    def split(raw)
      line = raw.scrub('?').gsub(ANSI, '')
      process_id = line[LOGGER_PREFIX, 1]
      line = line.sub(LOGGER_PREFIX, '') if process_id
      tags = line[TAGS]
      line = line[tags.length..] if tags
      ["#{process_id}#{tags}".strip, line.strip]
    end

    def process(key, message)
      publish(:on_line, message)
      if (query = parse_query(message))
        add_query(@open[key], query)
      elsif (match = STARTED.match(message))
        start(key, match)
      elsif (match = LOGRAGE.match(message))
        publish(:on_request, lograge_request(match, message))
      else
        update(key, message)
      end
    end

    def start(key, match)
      unfinished = @open.delete(key)
      unfinished ||= @open.shift.last if @open.size >= MAX_OPEN
      publish(:on_request, unfinished) if unfinished
      @open[key] = Request.new(verb: match[1], path: match[2], shapes: Hash.new(0))
    end

    def update(key, message)
      return unless (request = @open[key])

      if (match = COMPLETED.match(message))
        request.duration_ms = match[1].to_f
        request.query_count = uncached_count(message)
        publish(:on_request, @open.delete(key))
      elsif (match = PROCESSING.match(message))
        request.controller_action = match[1]
      end
    end

    def add_query(request, query)
      publish(:on_query, query)
      request.shapes[query.shape] += 1 if request && query.shape.match?(/\ASELECT/i)
    end

    def uncached_count(message)
      match = QUERY_COUNT.match(message)
      match && (match[1].to_i - match[2].to_i)
    end

    def parse_query(message)
      return if CACHED.match?(message)
      return unless (match = SQL.match(message))

      Query.new(shape: SqlShape.call(match[2]), duration_ms: match[1].to_f)
    end

    def lograge_request(match, message)
      controller = message[/\bcontroller=(\S+)/, 1]
      action = message[/\baction=(\S+)/, 1]
      Request.new(verb: match[1], path: match[2], duration_ms: match[3].to_f, shapes: {},
                  controller_action: controller && action && "#{controller}##{action}")
    end
  end
end
