# frozen_string_literal: true

require_relative "../turtle_formatter"

module TurtleFormatter
  module Tests
    PASS = "\e[32m✓\e[0m"
    FAIL = "\e[31m✗\e[0m"

    @results = { pass: 0, fail: 0 }

    def self.test(label, &block)
      block.call
      puts "#{PASS} #{label}"
      @results[:pass] += 1
    rescue => e
      puts "#{FAIL} #{label}"
      puts "  #{e.message.lines.first(4).map { |l| "    #{l}" }.join}"
      @results[:fail] += 1
    end

    def self.assert_eq(expected, actual)
      return if expected == actual
      diff = expected.lines.zip(actual.lines).each_with_index.map do |(e, a), i|
        next if e == a
        "  line #{i+1}:\n    exp: #{e.inspect}\n    got: #{a.inspect}"
      end.compact
      raise "Output mismatch:\n#{diff.join("\n")}\n\nFull expected:\n#{expected}\nFull got:\n#{actual}"
    end

    def self.fmt(input) = TurtleFormatter.format(input)

    # ─── Lexer smoke tests ──────────────────────────────────────────────────────
    puts "== Lexer =="

    test("tokenizes IRIREFs") do
      fmt("ex:a ex:b <http://example.org/> .")
    end

    test("tokenizes prefixed names with local") do
      fmt("ex:Alice a schema:Person .")
    end

    test("tokenizes string literals")      { fmt('ex:a ex:b "hello" .') }
    test("tokenizes lang-tagged strings")  { fmt('ex:a ex:b "hallo"@de .') }
    test("tokenizes integer literals")     { fmt("ex:a ex:b 42 .") }
    test("tokenizes decimal literals")     { fmt("ex:a ex:b 3.14 .") }
    test("tokenizes boolean true")         { fmt("ex:a ex:b true .") }
    test("tokenizes boolean false")        { fmt("ex:a ex:b false .") }
    test("tokenizes blank node subject")   { fmt("_:x ex:b ex:c .") }
    test("tokenizes collection")           { fmt("ex:a ex:b ( ex:x ex:y ) .") }

    # ─── Directives ─────────────────────────────────────────────────────────────
    puts "\n== Directives =="

    test("single prefix — @prefix form") do
      assert_eq "PREFIX ex: <https://example.org/>\n",
                fmt("@prefix ex: <https://example.org/> .")
    end

    test("single prefix — SPARQL PREFIX form") do
      assert_eq "PREFIX ex: <https://example.org/>\n",
                fmt("PREFIX ex: <https://example.org/>")
    end

    test("BASE directive") do
      assert_eq "BASE <https://example.org/>\n",
                fmt("BASE <https://example.org/>")
    end

    test("multiple prefixes are IRI-aligned") do
      input = <<~TTL
        @prefix rdf: <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .
        @prefix rdfs: <http://www.w3.org/2000/01/rdf-schema#> .
        @prefix schema: <https://schema.org/> .
      TTL
      output = fmt(input)
      # All IRI < should start at the same column
      cols = output.lines.map { |l| l.index("<") }.compact
      raise "PREFIX IRIs not aligned: #{cols.inspect}" unless cols.uniq.size == 1
    end

    test("default prefix (:) is preserved") do
      assert_eq "PREFIX : <https://example.org/>\n",
                fmt("@prefix : <https://example.org/> .")
    end

    # ─── Triples ────────────────────────────────────────────────────────────────
    puts "\n== Triples =="

    test("simple triple") do
      assert_eq "ex:Alice ex:name \"Alice\" .\n",
                fmt('ex:Alice ex:name "Alice" .')
    end

    test("'a' keyword is preserved") do
      assert_eq "ex:Alice a schema:Person .\n",
                fmt("ex:Alice a schema:Person .")
    end

    test("IRIREF subject and predicate") do
      assert_eq "<http://example.org/s> <http://example.org/p> <http://example.org/o> .\n",
                fmt("<http://example.org/s> <http://example.org/p> <http://example.org/o> .")
    end

    test("multiple predicates — each on its own line, aligned") do
      out = fmt('ex:Alice a schema:Person ; schema:name "Alice" .')
      lines = out.lines
      # Subject line ends with ;  second line has predicate then .
      raise "Expected semicolon on line 1" unless lines[0].strip.end_with?(";")
      pred_col = lines[1].index("schema:name")
      subj_len = "ex:Alice ".length
      raise "Predicate not aligned after subject+space (col #{pred_col} vs #{subj_len})" unless pred_col == subj_len
    end

    test("multiple objects — comma separated, continuation indented") do
      out = fmt("ex:Alice schema:knows ex:Bob, ex:Carol .")
      raise "Expected comma in output" unless out.include?(",")
      raise "Expected ex:Carol in output" unless out.include?("ex:Carol")
    end

    test("blank node property list — single predicate inline") do
      out = fmt("ex:a ex:b [ ex:p ex:o ] .")
      raise "Expected [ ... ] in output" unless out.match?(/\[.+\]/)
    end

    test("blank node property list — multiple predicates expanded") do
      out = fmt('ex:Alice schema:address [ a schema:PostalAddress ; schema:addressLocality "Brussels" ] .')
      raise "Expected multi-line BNPL" unless out.lines.size > 2
      raise "Expected 'a schema:PostalAddress'" unless out.include?("a schema:PostalAddress")
    end

    test("collection") do
      assert_eq "ex:a ex:b ( ex:x ex:y ex:z ) .\n",
                fmt("ex:a ex:b (ex:x ex:y ex:z) .")
    end

    test("empty collection") do
      assert_eq "ex:a ex:b () .\n",
                fmt("ex:a ex:b () .")
    end

    test("integer literal") do
      assert_eq "ex:a ex:age 42 .\n", fmt("ex:a ex:age 42 .")
    end

    test("decimal literal") do
      assert_eq "ex:a ex:ratio 3.14 .\n", fmt("ex:a ex:ratio 3.14 .")
    end

    test("boolean true") do
      assert_eq "ex:a ex:flag true .\n", fmt("ex:a ex:flag true .")
    end

    test("lang-tagged literal") do
      assert_eq "ex:a ex:name \"Hallo\"@de .\n",
                fmt('ex:a ex:name "Hallo"@de .')
    end

    test("lang-tagged numeric string") do
      assert_eq "ex:a ex:pub \"1\"@nl .\n",
                fmt('ex:a ex:pub "1"@nl .')
    end

    test("datatype literal") do
      assert_eq "ex:a ex:date \"2024-01-01\"^^xsd:date .\n",
                fmt('ex:a ex:date "2024-01-01"^^xsd:date .')
    end

    test("blank node subject") do
      assert_eq "[] ex:name \"Anonymous\" .\n",
                fmt('[] ex:name "Anonymous" .')
    end

    test("named blank node") do
      assert_eq "_:alice ex:name \"Alice\" .\n",
                fmt('_:alice ex:name "Alice" .')
    end

    test("statements separated by blank lines") do
      out = fmt("ex:a ex:p1 ex:o1 . ex:b ex:p2 ex:o2 .")
      raise "Expected blank line between statements" unless out.include?("\n\n")
    end

    # ─── Idempotency ────────────────────────────────────────────────────────────
    puts "\n== Idempotency =="

    [
      'ex:Alice a schema:Person ; schema:name "Alice" .',
      "ex:a ex:b ( ex:x ex:y ) .",
      "ex:a ex:b true .",
      "ex:a ex:b [] .",
      "@prefix ex: <https://example.org/> .\nex:a ex:b ex:c .",
    ].each_with_index do |input, i|
      test("idempotent ##{i + 1}: #{input[0..45]}") do
        first  = fmt(input)
        second = fmt(first)
        raise "Not idempotent!\nFirst:\n#{first}\nSecond:\n#{second}" unless first == second
      end
    end

    # ─── Real-world file ────────────────────────────────────────────────────────
    puts "\n== Real-world file =="

    test("formats examples/messy.ttl without error") do
      fmt(File.read(File.expand_path("../examples/messy.ttl", __dir__), encoding: "UTF-8"))
    end

    test("messy.ttl formats idempotently") do
      content = File.read(File.expand_path("../examples/messy.ttl", __dir__), encoding: "UTF-8")
      first  = fmt(content)
      second = fmt(first)
      raise "Not idempotent!" unless first == second
    end

    # ─── Summary ────────────────────────────────────────────────────────────────
    total = @results[:pass] + @results[:fail]
    puts "\n#{@results[:pass]}/#{total} tests passed"
    exit(@results[:fail] > 0 ? 1 : 0)
  end
end
