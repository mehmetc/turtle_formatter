# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name          = "turtle_formatter"
  spec.version       = "0.1.0"
  spec.authors       = ["Mehmet Celik"]
  spec.summary       = "An opinionated formatter for RDF Turtle (.ttl) files"
  spec.description   = <<~DESC
    A hand-rolled recursive-descent parser and formatter for the W3C Turtle
    serialisation format. Produces canonical, aligned output:
    - PREFIX declarations are IRI-column aligned
    - Predicates hang-indent under their subject
    - Multiple objects are comma-indented under the first object
    - Blank node property lists close at the enclosing subject column
    - Formatting is idempotent
  DESC
  spec.license       = "MIT"
  spec.required_ruby_version = ">= 2.7"
  spec.files         = Dir["lib/**/*.rb", "exe/*", "*.md", "*.gemspec"]
  spec.bindir        = "exe"
  spec.executables   = ["turtle-fmt"]
end
