; Highlight queries for authzed/tree-sitter-spicedb (.zed)
; Mirrors Emacs spicedb-ts-mode font-lock rules + upstream queries/highlights.scm.

[
  (comment)
  (caveat_comment)
] @comment

[
  "definition"
  "caveat"
  "permission"
  "relation"
  "use"
  "self"
  "partial"
  "import"
  "expiration"
  "and"
] @keyword

"with" @keyword.operator

(use_flag
  name: (identifier) @keyword)

[
  (string_literal)
  (caveat_string)
] @string

[
  "nil"
  "*"
] @constant.builtin

[
  "any"
  "all"
] @function.builtin

(type_identifier) @type
(permission_type_annotation
  (identifier) @type)
(partial_reference
  name: (identifier) @type)
(cel_type_identifier) @type

(relation
  name: (field_identifier) @variable.member)
(permission
  name: (method_identifier) @function.method)
(caveat_definition
  name: (func_identifier) @function)
(cel_variable_identifier) @variable.parameter

(field_identifier) @property
(func_identifier) @function
(method_identifier) @function.method.call

[
  "|"
  "+"
  "-"
  "&"
  "#"
  "->"
  "..."
  "="
] @operator

[
  "("
  ")"
  "<"
  ">"
  "{"
  "}"
] @punctuation.bracket

[
  ","
  ":"
  "."
  ";"
  "/"
] @punctuation.delimiter
