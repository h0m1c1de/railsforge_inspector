# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RailsforgeInspector::SqlShape do
  def shape(sql)
    described_class.call(sql)
  end

  it 'keeps table and column names' do
    expect(shape('SELECT "users".* FROM "users" WHERE "users"."id" = 42'))
      .to eq('SELECT "users".* FROM "users" WHERE "users"."id" = ?')
  end

  it 'gives the same shape to the same query with different values' do
    expect(shape('SELECT * FROM "a" WHERE id IN (1, 2, 3)')).to eq(shape('SELECT * FROM "a" WHERE id IN (4, 5)'))
  end

  it 'gives the same shape to PostgreSQL and SQLite placeholders' do
    expect(shape('SELECT * FROM "a" WHERE id = $1  [["id", 1]]')).to eq('SELECT * FROM "a" WHERE id = ?')
  end

  it 'joins the lists of a bulk insert' do
    expect(shape(%q{INSERT INTO "a" ("b") VALUES ('x'), ('y') RETURNING "id"}))
      .to eq('INSERT INTO "a" ("b") VALUES (?) RETURNING "id"')
  end

  {
    'binds' => 'SELECT * FROM "u" WHERE "u"."email" = $1  [["email", "secret@example.com"]]',
    'binds with escapes' => 'SELECT * FROM "u" WHERE "u"."email" = $1  [["email", "a\\"secret"]]',
    'string literals' => "SELECT * FROM u WHERE name = 'secret'",
    'doubled quotes' => "SELECT * FROM u WHERE name = 'O''secret'",
    'MySQL strings' => 'SELECT * FROM `u` WHERE `u`.`name` = "secret"',
    'MySQL strings without backticks' => 'SELECT * FROM u WHERE name = "secret"',
    'MySQL string lists' => 'SELECT * FROM u WHERE name IN ("a", "secret")',
    'MySQL inserts' => 'INSERT INTO u (name) VALUES ("secret")',
    'backslash escapes' => "SELECT * FROM u WHERE name = 'C:\\' AND b = 'secret'",
    'dollar quoting' => 'SELECT * FROM u WHERE name = $$secret$$',
    'comments' => 'SELECT * FROM u /*user:secret*/',
    'trailing comments' => 'SELECT * FROM u -- secret',
    'a string cut off by a line break' => "SELECT * FROM u WHERE name = 'secret"
  }.each do |label, sql|
    it "removes values held in #{label}" do
      expect(shape(sql)).to match(/\A(?:SELECT|INSERT)/)
      expect(shape(sql)).not_to include('secret')
    end
  end
end
