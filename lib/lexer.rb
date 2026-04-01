# frozen_string_literal: true

require "strscan"

module TurtleFormatter
  Token = Struct.new(:type, :value, :line, :col, :pos)

  class LexerError < StandardError; end

  class Lexer
    STRING_ESCAPE       = /\\(?:[tbnrf"'\\]|u[0-9A-Fa-f]{4}|U[0-9A-Fa-f]{8})/
    LONG_STRING_CONTENT = /(?:#{STRING_ESCAPE}|(?!"""|''')[\s\S])*/

    PN_BASE   = /[A-Za-z\u00C0-\u00D6\u00D8-\u00F6\u00F8-\u02FF\u0370-\u037D\u037F-\u1FFF\u200C-\u200D\u2070-\u218F\u2C00-\u2FEF\u3001-\uD7FF\uF900-\uFDCF\uFDF0-\uFFFD]/
    PN_CHARS  = /[A-Za-z0-9_\-\u00B7\u00C0-\u00D6\u00D8-\u00F6\u00F8-\u02FF\u0300-\u036F\u0370-\u037D\u037F-\u1FFF\u200C-\u200D\u2070-\u218F\u2C00-\u2FEF\u3001-\uD7FF\uF900-\uFDCF\uFDF0-\uFFFD]/
    PN_PREFIX = /(?:#{PN_BASE}(?:(?:#{PN_CHARS}|\.)*#{PN_CHARS})?)?/
    PN_LOCAL  = /(?:(?:#{PN_BASE}|[_:0-9])(?:(?:#{PN_CHARS}|[.:])*(?:#{PN_CHARS}|[:]))?)?/
    PNAME_RE  = /#{PN_PREFIX}:#{PN_LOCAL}/

    TOKENS = [
      [:WS,             /[ \t\r\n]+/],
      [:COMMENT,        /#[^\n]*/],
      [:BASE,           /(?:@base|BASE)(?=\s)/],
      [:PREFIX,         /(?:@prefix|PREFIX)(?=\s)/],
      [:TRUE,           /true(?!:)(?!#{PN_CHARS})/],
      [:FALSE,          /false(?!:)(?!#{PN_CHARS})/],
      [:A,              /a(?!:)(?!#{PN_CHARS})/],
      [:IRIREF,         /<(?:[^\x00-\x20<>"{}|^`\\]|\\u[0-9A-Fa-f]{4}|\\U[0-9A-Fa-f]{8})*>/],
      [:BLANK_NODE,     /_:(?:(?:#{PN_BASE}|[0-9_])(?:(?:#{PN_CHARS}|\.)*#{PN_CHARS})?)?/],
      [:PNAME,          PNAME_RE],
      [:DOUBLE,         /[+-]?(?:[0-9]+\.[0-9]*[eE][+-]?[0-9]+|\.[0-9]+[eE][+-]?[0-9]+|[0-9]+[eE][+-]?[0-9]+)/],
      [:DECIMAL,        /[+-]?[0-9]*\.[0-9]+/],
      [:INTEGER,        /[+-]?[0-9]+/],
      [:LONG_STRING_DQ, /"""#{LONG_STRING_CONTENT}"""/],
      [:LONG_STRING_SQ, /'''#{LONG_STRING_CONTENT}'''/],
      [:STRING_DQ,      /"(?:#{STRING_ESCAPE}|[^"\\])*"/],
      [:STRING_SQ,      /'(?:#{STRING_ESCAPE}|[^'\\])*'/],
      [:CARET_CARET,    /\^\^/],
      [:LANGTAG,        /@[a-zA-Z]+(?:-[a-zA-Z0-9]+)*/],
      [:DOT,            /\./],
      [:SEMICOLON,      /;/],
      [:COMMA,          /,/],
      [:LBRACKET,       /\[/],
      [:RBRACKET,       /\]/],
      [:LPAREN,         /\(/],
      [:RPAREN,         /\)/],
    ].freeze

    def initialize(input)
      @source  = input.dup.force_encoding("UTF-8")
      @scanner = StringScanner.new(@source)
      @line    = 1
      @col     = 1
    end

    attr_reader :source

    def tokenize
      tokens = []

      until @scanner.eos?
        matched  = false
        tok_line = @line
        tok_col  = @col
        tok_pos  = @scanner.pos

        TOKENS.each do |type, pattern|
          value = @scanner.scan(pattern)
          next unless value

          matched = true

          unless type == :WS || type == :COMMENT
            tokens << Token.new(type, value, tok_line, tok_col, tok_pos)
          end

          # Advance line/col counters over the matched text
          newlines = value.count("\n")
          if newlines > 0
            @line += newlines
            @col   = value.length - value.rindex("\n") - 1 + 1
          else
            @col += value.length
          end

          break
        end

        unless matched
          raise LexerError,
            "Unexpected character #{@scanner.peek(3).inspect} at line #{@line}, col #{@col}"
        end
      end

      tokens << Token.new(:EOF, nil, @line, @col, @scanner.pos)
      tokens
    end
  end
end
