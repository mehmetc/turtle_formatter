# frozen_string_literal: true

module TurtleFormatter
  module AST
    Document            = Struct.new(:directives, :statements)
    BaseDecl            = Struct.new(:iri)
    PrefixDecl          = Struct.new(:name, :iri)   # name is "" for default prefix
    TripleStatement     = Struct.new(:subject, :predicate_object_lists)
    PredicateObjectList = Struct.new(:predicate, :objects)
    BlankNodePropertyList = Struct.new(:predicate_object_lists)
    Collection          = Struct.new(:items)

    # Terminals
    IRI         = Struct.new(:value)           # <...>
    PrefixedName = Struct.new(:prefix, :local) # prefix:local  (prefix may be "")
    RDFType     = Struct.new(:nothing)         # 'a'  keyword
    BlankNode   = Struct.new(:label)           # _:label or nil for anonymous []
    Literal     = Struct.new(:value, :lang, :datatype) # lang XOR datatype may be nil
  end
end
