# frozen_string_literal: true

require_relative "ast"
require_relative "lexer"

module TurtleFormatter
  class ParseError < StandardError; end

  class Parser
    def initialize(tokens, source = "")
      @tokens = tokens
      @pos    = 0
      @source = source
    end

    def self.parse(input)
      lexer  = Lexer.new(input)
      tokens = lexer.tokenize
      new(tokens, lexer.source).parse_document
    end

    # turtleDoc ::= statement*
    def parse_document
      directives = []
      statements = []

      until peek(:EOF)
        if peek(:BASE) || peek(:PREFIX)
          directives << parse_directive
        else
          statements << parse_statement
        end
      end

      AST::Document.new(directives, statements)
    end

    private

    # --- Directives ---

    def parse_directive
      if peek(:BASE)
        consume(:BASE)
        iri = parse_iriref
        consume_optional(:DOT)
        AST::BaseDecl.new(iri)
      elsif peek(:PREFIX)
        consume(:PREFIX)
        # The namespace token is a PNAME like "ex:" (local part is empty)
        ns_token = consume(:PNAME)
        prefix_name = ns_token.value.split(":", 2).first || ""
        iri = parse_iriref
        consume_optional(:DOT)
        AST::PrefixDecl.new(prefix_name, iri)
      else
        error("Expected @base or @prefix directive")
      end
    end

    # --- Statements ---

    def parse_statement
      triple = parse_triples
      consume(:DOT)
      triple
    end

    # triples ::= subject predicateObjectList | blankNodePropertyList predicateObjectList?
    def parse_triples
      if peek(:LBRACKET)
        subject = parse_blank_node_property_list
        pol = peek(:DOT) ? [] : parse_predicate_object_list
        AST::TripleStatement.new(subject, pol)
      else
        subject = parse_subject
        pol = parse_predicate_object_list
        AST::TripleStatement.new(subject, pol)
      end
    end

    # subject ::= iri | BlankNode | collection
    def parse_subject
      case current_type
      when :LPAREN     then parse_collection
      when :BLANK_NODE then parse_blank_node_token
      when :LBRACKET   then parse_blank_node_property_list
      when :IRIREF     then parse_iriref
      when :PNAME      then parse_prefixed_name
      else error("Expected subject, got #{current_type.inspect} (#{current_token.value.inspect})")
      end
    end

    # predicateObjectList ::= verb objectList (';' (verb objectList)?)*
    def parse_predicate_object_list
      result = [parse_predicate_objects]

      while peek(:SEMICOLON)
        consume(:SEMICOLON)
        break if peek(:DOT) || peek(:RBRACKET) || peek(:EOF)
        break unless can_start_verb?
        result << parse_predicate_objects
      end

      result
    end

    def parse_predicate_objects
      pred    = parse_verb
      objects = parse_object_list
      AST::PredicateObjectList.new(pred, objects)
    end

    # verb ::= 'a' | iri
    def parse_verb
      if peek(:A)
        consume(:A)
        AST::RDFType.new(nil)
      else
        parse_iri_or_prefixed_name
      end
    end

    # objectList ::= object (',' object)*
    def parse_object_list
      objects = [parse_object]
      while peek(:COMMA)
        consume(:COMMA)
        objects << parse_object
      end
      objects
    end

    # object ::= iri | BlankNode | collection | blankNodePropertyList | literal
    def parse_object
      case current_type
      when :LPAREN                                         then parse_collection
      when :LBRACKET                                       then parse_blank_node_property_list
      when :BLANK_NODE                                     then parse_blank_node_token
      when :STRING_DQ, :STRING_SQ,
           :LONG_STRING_DQ, :LONG_STRING_SQ,
           :INTEGER, :DECIMAL, :DOUBLE,
           :TRUE, :FALSE                                   then parse_literal
      when :IRIREF                                         then parse_iriref
      when :PNAME                                          then parse_prefixed_name
      else error("Expected object, got #{current_type.inspect} (#{current_token.value.inspect})")
      end
    end

    # blankNodePropertyList ::= '[' predicateObjectList? ']'
    def parse_blank_node_property_list
      consume(:LBRACKET)
      pol = peek(:RBRACKET) ? [] : parse_predicate_object_list
      consume(:RBRACKET)
      AST::BlankNodePropertyList.new(pol)
    end

    # collection ::= '(' object* ')'
    def parse_collection
      consume(:LPAREN)
      items = []
      items << parse_object until peek(:RPAREN)
      consume(:RPAREN)
      AST::Collection.new(items)
    end

    # --- Terminals ---

    def parse_iriref
      t = consume(:IRIREF)
      AST::IRI.new(t.value[1..-2]) # strip < >
    end

    def parse_prefixed_name
      t = consume(:PNAME)
      prefix, local = t.value.split(":", 2)
      AST::PrefixedName.new(prefix || "", local || "")
    end

    def parse_iri_or_prefixed_name
      case current_type
      when :IRIREF then parse_iriref
      when :PNAME  then parse_prefixed_name
      else error("Expected IRI or prefixed name, got #{current_type.inspect}")
      end
    end

    def parse_blank_node_token
      t = consume(:BLANK_NODE)
      label = t.value.length > 2 ? t.value[2..] : nil # strip _:, nil if bare _:
      AST::BlankNode.new(label)
    end

    def parse_literal
      case current_type
      when :STRING_DQ, :STRING_SQ, :LONG_STRING_DQ, :LONG_STRING_SQ
        t = advance
        value = strip_string_quotes(t.value)
        if peek(:LANGTAG)
          AST::Literal.new(value, advance.value[1..], nil)
        elsif peek(:CARET_CARET)
          advance # consume ^^
          AST::Literal.new(value, nil, parse_iri_or_prefixed_name)
        else
          AST::Literal.new(value, nil, nil)
        end
      when :INTEGER, :DECIMAL, :DOUBLE
        AST::Literal.new(advance.value, nil, nil)
      when :TRUE
        advance
        AST::Literal.new("true", nil, nil)
      when :FALSE
        advance
        AST::Literal.new("false", nil, nil)
      else
        error("Expected literal, got #{current_type.inspect}")
      end
    end

    def strip_string_quotes(raw)
      raw.start_with?('"""', "'''") ? raw[3..-4] : raw[1..-2]
    end

    # --- Helpers ---

    def can_start_verb?
      %i[A IRIREF PNAME].include?(current_type)
    end

    def current_token = @tokens[@pos]
    def current_type  = @tokens[@pos].type

    def peek(type) = current_type == type

    def advance
      tok = @tokens[@pos]
      @pos += 1
      tok
    end

    def consume(type)
      tok = current_token
      error("Expected #{type}, got #{current_type.inspect} (#{tok.value.inspect})") unless tok.type == type
      advance
    end

    def consume_optional(type)
      advance if peek(type)
    end

    def error(msg)
      tok = current_token
      loc = "line #{tok.line}, col #{tok.col}"
      excerpt = source_excerpt(tok.line, tok.col, tok.value&.length || 1)
      raise ParseError, "#{msg}\n  --> #{loc}\n#{excerpt}"
    end

    CONTEXT_LINES = 1  # lines of context above/below the error line

    def source_excerpt(err_line, err_col, tok_len)
      return "" if @source.empty?

      lines = @source.lines
      total = lines.length

      # Line numbers are 1-based; clamp to valid range
      err_idx   = (err_line - 1).clamp(0, total - 1)
      first_idx = [err_idx - CONTEXT_LINES, 0].max
      last_idx  = [err_idx + CONTEXT_LINES, total - 1].min

      # Width of the widest line number we'll print
      gutter = (last_idx + 1).to_s.length

      result = +""
      result << "  #{" " * gutter} |\n"

      (first_idx..last_idx).each do |i|
        lineno  = i + 1
        content = lines[i].chomp
        marker  = lineno == err_line ? ">" : " "
        result << "  #{marker} #{lineno.to_s.rjust(gutter)} | #{content}\n"

        if lineno == err_line
          # Caret: err_col is 1-based, pad to point at the token start
          pad   = [err_col - 1, 0].max
          hats  = "^" * [tok_len, 1].max
          result << "  #{" " * gutter}   #{" " * pad}#{hats}\n"
        end
      end

      result
    end
  end
end
