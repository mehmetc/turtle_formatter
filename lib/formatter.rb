# frozen_string_literal: true

require_relative "ast"

module TurtleFormatter
  class Formatter
    LINE_WIDTH = 100  # generous; Turtle lines with IRIs get long

    def initialize(options = {})
      @indent = options.fetch(:indent, 2)
    end

    def format(document)
      parts = []
      parts << format_directives(document.directives) unless document.directives.empty?
      parts << document.statements.map { |s| format_statement(s) }.join("\n\n") unless document.statements.empty?
      parts.join("\n\n") + "\n"
    end

    private

    # ─── Directives ─────────────────────────────────────────────────────────────

    def format_directives(directives)
      lines = directives.map { |d| format_directive(d) }

      # Align IRI columns across all PREFIX lines
      prefix_lines = lines.select { |l| l.start_with?("PREFIX") }
      if prefix_lines.size > 1
        max_col = prefix_lines.map { |l| l.index("<") }.compact.max
        lines = lines.map do |line|
          next line unless line.start_with?("PREFIX")
          col = line.index("<")
          line.insert(col, " " * (max_col - col))
        end
      end

      lines.join("\n")
    end

    def format_directive(d)
      case d
      when AST::BaseDecl   then "BASE #{emit_iri(d.iri)}"
      when AST::PrefixDecl then "PREFIX #{d.name}: #{emit_iri(d.iri)}"
      end
    end

    # ─── Statements ─────────────────────────────────────────────────────────────

    def format_statement(stmt)
      subj = emit_node(stmt.subject, 0)
      pol  = stmt.predicate_object_lists
      return "#{subj} ." if pol.empty?

      # Predicates hang-indent under the subject + 1 space
      pred_col = subj.length + 1
      body     = format_pol_list(pol, pred_col, subj.length)
      "#{subj} #{body} ."
    end

    # Format a predicate-object list.
    # pred_col  : column of the first (and continuation) predicates
    # close_col : column to use when closing a BNPL that spans lines (= subject col)
    def format_pol_list(pol, pred_col, close_col = 0)
      indent = " " * pred_col
      pol.map { |p| format_pol(p, pred_col, close_col) }.join(" ;\n#{indent}")
    end

    def format_pol(pol, pred_col, close_col = 0)
      pred    = emit_predicate(pol.predicate)
      obj_col = pred_col + pred.length + 1
      objs    = pol.objects

      if objs.size == 1
        "#{pred} #{emit_node(objs.first, obj_col, close_col)}"
      else
        obj_indent = " " * obj_col
        items = objs.map.with_index do |o, i|
          str = emit_node(o, obj_col, close_col)
          i.zero? ? str : "#{obj_indent}#{str}"
        end
        "#{pred} #{items.join(",\n")}"
      end
    end

    # ─── Node emitters ──────────────────────────────────────────────────────────

    # col       : column at which this node appears (for BNPL layout)
    # close_col : column where a multi-line BNPL's ']' should land
    def emit_node(node, col = 0, close_col = 0)
      case node
      when AST::IRI                   then emit_iri(node)
      when AST::PrefixedName          then emit_prefixed_name(node)
      when AST::RDFType               then "a"
      when AST::BlankNode             then emit_blank_node(node)
      when AST::Literal               then emit_literal(node)
      when AST::BlankNodePropertyList then emit_bnpl(node, col, close_col)
      when AST::Collection            then emit_collection(node)
      else raise "Unknown AST node: #{node.class}"
      end
    end

    def emit_predicate(node) = node.is_a?(AST::RDFType) ? "a" : emit_node(node)

    def emit_iri(node)           = "<#{node.value}>"
    def emit_prefixed_name(node) = node.local.empty? ? "#{node.prefix}:" : "#{node.prefix}:#{node.local}"
    def emit_blank_node(node)    = node.label ? "_:#{node.label}" : "[]"

    def emit_literal(node)
      val = node.value
      # Pass-through numeric and boolean literals unchanged
      return val if node.lang.nil? && node.datatype.nil? &&
                    val.match?(/\A(?:true|false|[+-]?[0-9]+(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?)\z/i)

      str = emit_string(val)
      if node.lang
        "#{str}@#{node.lang}"
      elsif node.datatype
        "#{str}^^#{emit_node(node.datatype)}"
      else
        str
      end
    end

    def emit_string(value)
      if value.include?("\n") || (value.include?('"') && !value.include?("'"))
        escaped = value.gsub("\\", "\\\\\\\\").gsub("'", "\\'")
        "'''#{escaped}'''"
      else
        escaped = value.gsub("\\", "\\\\\\\\").gsub('"', '\\"')
        "\"#{escaped}\""
      end
    end

    # Blank node property list layout:
    #
    #   col       : column at which '[' will appear
    #   close_col : column where ']' should land (= the enclosing statement's subject col)
    #
    # Decision tree:
    #   1. Single predicate and whole thing fits on current line  →  [ pred obj ]
    #   2. Multi-predicate OR doesn't fit                         →  expanded block:
    #        [
    #          pred obj ;          ← close_col + @indent
    #          pred obj
    #        ]                     ← close_col
    #
    def emit_bnpl(node, col, close_col = 0)
      pol = node.predicate_object_lists
      return "[]" if pol.empty?

      inner_col    = close_col + @indent
      inner_indent = " " * inner_col
      close_indent = " " * close_col

      if pol.size == 1
        inner = format_pol(pol.first, col + 2, close_col)
        candidate = "[ #{inner} ]"
        return candidate if col + candidate.length <= LINE_WIDTH
      end

      chunks     = pol.map { |p| format_pol(p, inner_col, close_col) }
      inner_body = chunks.join(" ;\n#{inner_indent}")
      "[\n#{inner_indent}#{inner_body}\n#{close_indent}]"
    end

    def emit_collection(node)
      return "()" if node.items.empty?
      "( #{node.items.map { |i| emit_node(i) }.join(" ")} )"
    end
  end
end
