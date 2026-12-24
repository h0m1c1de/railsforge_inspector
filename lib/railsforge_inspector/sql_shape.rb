# frozen_string_literal: true

module RailsforgeInspector
  # Reduces a logged SQL statement to its shape: the same query with every value
  # removed. Reports only ever hold shapes, so they carry no customer data.
  module SqlShape
    BINDS = /\s+\[(?:\[|nil).*\z/m
    COMMENT = %r{/\*.*?(?:\*/|\z)|(?:\s|\A)(?:--|#).*\z}m
    STRING = /'(?:[^']|'')*'/
    DOUBLE_QUOTED = /"[^"]*"/
    PLAIN_IDENTIFIER = /\A"\w+"\z/
    NUMBER = /\$?(?<!\w)\d+(?:\.\d+)?(?:e[+-]?\d+)?\b/i
    LIST = /\(\s*\?(?:\s*,\s*\?)+\s*\)/
    VALUES = /\bVALUES\b.*?(?=\bRETURNING\b|\bON (?:CONFLICT|DUPLICATE)\b|\z)/im
    # Double quotes hold a value, not a name, in these two places.
    QUOTED_LIST = /\bIN\s*\(\s*"[^)]*\)/i
    QUOTED_VALUE = /([=<>]\s*|\bLIKE\s+)"[^"]*"(?!\.)/i
    # Escapes and dollar quoting make it unsafe to guess where a string ends.
    UNUSUAL_QUOTING = /\\|\$[a-z_]*\$/i
    TABLE = /\b(?:FROM|INTO|UPDATE|JOIN)\s+["`]?(?:\w+["`]?\.["`]?)?(\w+)/i

    module_function

    def call(sql)
      sql = sql.sub(BINDS, '')
      return outline(sql) if UNUSUAL_QUOTING.match?(sql)

      shape = strip_strings(sql)
      return outline(sql) if shape.include?("'") || shape.count('"').odd?

      shape.gsub(COMMENT, ' ').gsub(NUMBER, '?').gsub(LIST, '(?)').sub(VALUES, 'VALUES (?) ')
           .gsub(/\s+/, ' ').strip
    end

    def table(shape)
      shape[TABLE, 1]
    end

    # MySQL allows "double quoted" strings and quotes identifiers with backticks.
    def strip_strings(sql)
      mysql = sql.include?('`')
      unquoted = sql.gsub(STRING, '?').gsub(QUOTED_LIST, 'IN (?)').gsub(QUOTED_VALUE, '\1?')
      unquoted.gsub(DOUBLE_QUOTED) do |quoted|
        !mysql && PLAIN_IDENTIFIER.match?(quoted) ? quoted : '?'
      end
    end

    def outline(sql)
      "#{sql[/\A\w+/].to_s.upcase} (details hidden: unusual quoting)"
    end
    private_class_method :strip_strings, :outline
  end
end
