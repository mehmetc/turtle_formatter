#!/usr/bin/env ruby
# frozen_string_literal: true

$LOAD_PATH.unshift(File.expand_path("../../", __FILE__))
require "turtle_formatter"

if ARGV.empty? && $stdin.tty?
  warn "Usage: turtle-fmt [file.ttl ...]"
  warn "       cat file.ttl | turtle-fmt"
  exit 1
end

begin
  input = ARGV.any? ? ARGV.map { |f| File.read(f) }.join("\n") : $stdin.read
  puts TurtleFormatter.format(input)
rescue TurtleFormatter::LexerError, TurtleFormatter::ParseError => e
  warn "Error: #{e.message}"
  exit 1
end
