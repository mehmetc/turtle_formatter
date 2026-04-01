# turtle-fmt

An opinionated formatter for RDF Turtle (`.ttl`) files, written in pure Ruby with no runtime dependencies.

## Features

- **Prefix alignment** — all `PREFIX` IRI values align to the same column
- **Predicate hang-indent** — each predicate aligns under the subject
- **Object continuation indent** — comma-separated objects indent under the first object
- **BNPL layout** — blank node property lists close at the enclosing subject column
- **Idempotent** — formatting twice gives the same result as formatting once
- **SPARQL-style directives** — always emits `PREFIX`/`BASE` (no `@`-forms)
- **No dependencies** — only `strscan` from Ruby's stdlib

## Example

Input (messy):
```turtle
@prefix rdf: <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .
@prefix schema: <https://schema.org/> .

ex:Alice a schema:Person ;
    schema:name "Alice" ;
schema:knows ex:Bob, ex:Carol .
```

Output:
```turtle
PREFIX rdf:    <http://www.w3.org/1999/02/22-rdf-syntax-ns#>
PREFIX schema: <https://schema.org/>

ex:Alice a schema:Person ;
         schema:name "Alice" ;
         schema:knows ex:Bob,
                      ex:Carol .
```

## Installation

```sh
gem install turtle_formatter   # once published
# or from source:
gem build turtle_formatter.gemspec && gem install turtle_formatter-*.gem
```

## CLI usage

```sh
# Format a file to stdout
turtle-fmt input.ttl

# Format multiple files (concatenated)
turtle-fmt *.ttl

# Read from stdin
cat input.ttl | turtle-fmt

# Check mode (CI-friendly — exits 1 if any file is not already formatted)
turtle-fmt --check input.ttl

# Custom indent width for BNPL (default: 2)
turtle-fmt --indent 4 input.ttl
```

## Library usage

```ruby
require "turtle_formatter"

# One-shot
formatted = TurtleFormatter.format(File.read("input.ttl", encoding: "UTF-8"))

# With options
fmt = TurtleFormatter::Formatter.new(indent: 4)
doc = TurtleFormatter::Parser.parse(source)
puts fmt.format(doc)
```

## Architecture

```
turtle_formatter/
├── lib/
│   ├── lexer.rb       # StringScanner-based tokenizer
│   ├── ast.rb         # Struct-based AST node types
│   ├── parser.rb      # Recursive-descent parser → AST
│   └── formatter.rb   # AST walker → formatted string
├── exe/
│   └── turtle-fmt     # CLI binary
├── spec/
│   └── test.rb        # Plain-Ruby test suite (no RSpec)
└── examples/
    └── messy.ttl      # Example input
```

## Supported grammar

Covers the full [W3C Turtle grammar](https://www.w3.org/TR/turtle/#sec-grammar):
- `@prefix` / `PREFIX` declarations
- `@base` / `BASE` declarations  
- Prefixed names, full IRIREFs, blank nodes (`_:label`, `[]`)
- All literal forms: strings, long strings, language tags, datatype IRIs
- Numeric literals: integer, decimal, double
- Boolean literals: `true`, `false`
- Blank node property lists `[ pred obj ; ... ]`
- Collections `( item item )`
- `a` keyword (shorthand for `rdf:type`)
- Comments (stripped on format)
- Unicode in IRIs, literals, and prefixed names

## Known limitations

- Does not perform prefix compaction (expanding `<http://...>` → `ex:...`)  
  This would require tracking declared prefixes during formatting.
- Does not sort statements or predicates (preserves document order)
- Very long subjects with deep nesting may exceed `LINE_WIDTH = 100`
