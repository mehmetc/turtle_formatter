# frozen_string_literal: true

require_relative "lib/lexer"
require_relative "lib/ast"
require_relative "lib/parser"
require_relative "lib/formatter"

module TurtleFormatter
  def self.format(input, options = {})
    doc = Parser.parse(input)
    Formatter.new(options).format(doc)
  end
end
