//
//  TreeSitterHighlighter.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import Foundation
import SwiftTreeSitter
import TreeSitterSwift
import TreeSitterJSON
import TreeSitterPython
import TreeSitterJavaScript
import TreeSitterTypeScript
import TreeSitterRust
import TreeSitterGo
import TreeSitterC
import TreeSitterCPP
import TreeSitterRuby
import TreeSitterHTML
import TreeSitterCSS
import TreeSitterBash
import TreeSitterJava

// The real tree-sitter engine. It parses the buffer and runs a `highlights` query, mapping
// capture names onto our TokenType. Languages without a wired grammar (and any parse failure)
// fall through to the hand-rolled ScannerHighlighter, so the editor is always coloured.
//
// The embedded queries are deliberately predicate-free (no `#match?`/`#eq?`): this engine doesn't
// evaluate predicates, so every pattern is built from node types and literal-token lists only.
//
// `Language` here is sleepy's own enum (same-module declarations win over the imported
// SwiftTreeSitter.Language, which we always spell out in full).
final class TreeSitterHighlighter: SyntaxHighlighting {
    private struct Grammar {
        let language: SwiftTreeSitter.Language
        let query: Query
    }

    private let scanner = ScannerHighlighter()
    private var grammars: [Language: Grammar] = [:]
    private var unavailable: Set<Language> = []

    func tokens(for text: String, language: Language) -> [SyntaxToken] {
        guard let grammar = grammar(for: language) else {
            return scanner.tokens(for: text, language: language)
        }

        let parser = Parser()
        do {
            try parser.setLanguage(grammar.language)
        } catch {
            return scanner.tokens(for: text, language: language)
        }
        guard let tree = parser.parse(text) else {
            return scanner.tokens(for: text, language: language)
        }

        var tokens: [SyntaxToken] = []
        for match in grammar.query.execute(in: tree) {
            for capture in match.captures {
                guard let name = grammar.query.captureName(for: capture.index) else { continue }
                tokens.append(SyntaxToken(range: capture.node.range, type: Self.tokenType(for: name)))
            }
        }
        return tokens
    }

    // Build (and cache) the parser + compiled query for a language the first time it's needed.
    private func grammar(for language: Language) -> Grammar? {
        if let cached = grammars[language] { return cached }
        if unavailable.contains(language) { return nil }

        guard let source = Self.grammarSource(for: language) else {
            unavailable.insert(language)
            return nil
        }
        do {
            let query = try Query(language: source.language, data: Data(source.highlights.utf8))
            let grammar = Grammar(language: source.language, query: query)
            grammars[language] = grammar
            return grammar
        } catch {
            print("tree-sitter query failed for \(language.rawValue): \(error)")
            unavailable.insert(language)
            return nil
        }
    }

    private static func grammarSource(for language: Language) -> (language: SwiftTreeSitter.Language, highlights: String)? {
        switch language {
        case .swift: (SwiftTreeSitter.Language(language: tree_sitter_swift()), swiftHighlights)
        case .json: (SwiftTreeSitter.Language(language: tree_sitter_json()), jsonHighlights)
        case .python: (SwiftTreeSitter.Language(language: tree_sitter_python()), pythonHighlights)
        case .javascript: (SwiftTreeSitter.Language(language: tree_sitter_javascript()), javascriptHighlights)
        case .typescript: (SwiftTreeSitter.Language(language: tree_sitter_typescript()), typescriptHighlights)
        case .rust: (SwiftTreeSitter.Language(language: tree_sitter_rust()), rustHighlights)
        case .go: (SwiftTreeSitter.Language(language: tree_sitter_go()), goHighlights)
        case .c: (SwiftTreeSitter.Language(language: tree_sitter_c()), cHighlights)
        case .cpp: (SwiftTreeSitter.Language(language: tree_sitter_cpp()), cppHighlights)
        case .ruby: (SwiftTreeSitter.Language(language: tree_sitter_ruby()), rubyHighlights)
        case .html: (SwiftTreeSitter.Language(language: tree_sitter_html()), htmlHighlights)
        case .css: (SwiftTreeSitter.Language(language: tree_sitter_css()), cssHighlights)
        case .shell: (SwiftTreeSitter.Language(language: tree_sitter_bash()), bashHighlights)
        case .java: (SwiftTreeSitter.Language(language: tree_sitter_java()), javaHighlights)
        default: nil
        }
    }

    // Collapse a tree-sitter capture name (e.g. "string.special.key") onto a TokenType.
    private static func tokenType(for capture: String) -> TokenType {
        if capture == "string.special.key" { return .property }
        let root = capture.split(separator: ".").first.map(String.init) ?? capture
        switch root {
        case "keyword": return .keyword
        case "string", "char", "escape": return .string
        case "number", "float": return .number
        case "comment": return .comment
        case "type", "constructor": return .type
        case "function", "method": return .function
        case "property", "field": return .property
        case "constant", "boolean": return .constant
        case "variable", "parameter": return .variable
        case "operator": return .operator
        case "punctuation", "delimiter", "bracket": return .punctuation
        case "attribute", "annotation": return .attribute
        default: return .plain
        }
    }

    // MARK: - Highlight queries (embedded so there's no resource bundle to locate)

    // Built from tree-sitter-swift's node-types.json: every named node and every keyword literal here
    // is a real symbol in the grammar, so the query compiles (a bad symbol would throw and silently
    // drop Swift back to the scanner). Strings are captured as whole literals (interpolation included)
    // to keep the query free of quote-escaping.
    private static let swiftHighlights = """
    (comment) @comment
    (multiline_comment) @comment
    (shebang_line) @comment
    (line_string_literal) @string
    (multi_line_string_literal) @string
    (raw_string_literal) @string
    (integer_literal) @number
    (hex_literal) @number
    (oct_literal) @number
    (bin_literal) @number
    (real_literal) @number
    (boolean_literal) @constant.builtin
    "nil" @constant.builtin
    (type_identifier) @type
    (attribute) @attribute
    (self_expression) @keyword
    (super_expression) @keyword
    (else) @keyword
    (where_keyword) @keyword
    (catch_keyword) @keyword
    (default_keyword) @keyword
    (throw_keyword) @keyword
    (throws) @keyword
    (function_declaration name: (simple_identifier) @function)
    (call_expression (simple_identifier) @function)
    ["actor" "any" "as" "as!" "as?" "associatedtype" "async" "await" "borrowing" "break" "case" "class" "consume" "consuming" "continue" "convenience" "deinit" "distributed" "do" "dynamic" "each" "enum" "extension" "fallthrough" "fileprivate" "final" "for" "func" "get" "guard" "if" "import" "in" "indirect" "init" "inout" "internal" "is" "lazy" "let" "macro" "mutating" "nonisolated" "nonmutating" "open" "operator" "optional" "override" "package" "postfix" "precedencegroup" "prefix" "private" "protocol" "public" "repeat" "required" "return" "set" "some" "static" "struct" "subscript" "switch" "try" "try!" "try?" "typealias" "unowned" "unsafe" "var" "weak" "while" "willSet" "didSet" "yield" "#if" "#elseif" "#else" "#endif"] @keyword
    """

    private static let jsonHighlights = """
    (pair key: (_) @string.special.key)
    (string) @string
    (number) @number
    [(null) (true) (false)] @constant.builtin
    (escape_sequence) @escape
    (comment) @comment
    """

    private static let pythonHighlights = """
    (comment) @comment
    (string) @string
    (escape_sequence) @escape
    (integer) @number
    (float) @number
    [(true) (false) (none)] @constant.builtin
    (decorator) @attribute
    (call function: (identifier) @function)
    (function_definition name: (identifier) @function)
    (class_definition name: (identifier) @type)
    ["def" "class" "lambda" "if" "elif" "else" "for" "while" "with" "as" "try" "except" "finally" "raise" "return" "yield" "import" "from" "pass" "break" "continue" "and" "or" "not" "in" "is" "del" "global" "nonlocal" "assert" "async" "await"] @keyword
    """

    private static let javascriptHighlights = """
    (comment) @comment
    (string) @string
    (template_string) @string
    (regex) @string
    (number) @number
    [(true) (false) (null) (undefined)] @constant.builtin
    (call_expression function: (identifier) @function)
    (function_declaration name: (identifier) @function)
    (method_definition name: (property_identifier) @function)
    (property_identifier) @property
    ["function" "return" "if" "else" "for" "while" "do" "switch" "case" "default" "break" "continue" "throw" "try" "catch" "finally" "new" "delete" "typeof" "instanceof" "in" "of" "void" "class" "extends" "const" "let" "var" "import" "export" "from" "as" "async" "await" "yield" "static" "get" "set"] @keyword
    """

    private static let typescriptHighlights = """
    (comment) @comment
    (string) @string
    (template_string) @string
    (number) @number
    [(true) (false) (null) (undefined)] @constant.builtin
    (type_identifier) @type
    (predefined_type) @type
    (call_expression function: (identifier) @function)
    (function_declaration name: (identifier) @function)
    (method_definition name: (property_identifier) @function)
    (property_identifier) @property
    ["function" "return" "if" "else" "for" "while" "do" "switch" "case" "default" "break" "continue" "throw" "try" "catch" "finally" "new" "delete" "typeof" "instanceof" "in" "of" "void" "class" "extends" "implements" "interface" "type" "enum" "namespace" "const" "let" "var" "import" "export" "from" "as" "async" "await" "yield" "static" "public" "private" "protected" "readonly" "abstract" "declare" "get" "set"] @keyword
    """

    private static let rustHighlights = """
    (line_comment) @comment
    (block_comment) @comment
    (string_literal) @string
    (raw_string_literal) @string
    (char_literal) @string
    (escape_sequence) @escape
    (integer_literal) @number
    (float_literal) @number
    (boolean_literal) @constant.builtin
    (type_identifier) @type
    (primitive_type) @type
    (field_identifier) @property
    (attribute_item) @attribute
    (call_expression function: (identifier) @function)
    (function_item name: (identifier) @function)
    ["fn" "let" "mut" "const" "static" "struct" "enum" "trait" "impl" "for" "while" "loop" "if" "else" "match" "return" "break" "continue" "use" "mod" "pub" "crate" "as" "where" "move" "ref" "dyn" "async" "await" "unsafe" "extern" "type"] @keyword
    """

    private static let goHighlights = """
    (comment) @comment
    (interpreted_string_literal) @string
    (raw_string_literal) @string
    (rune_literal) @string
    (escape_sequence) @escape
    (int_literal) @number
    (float_literal) @number
    (imaginary_literal) @number
    [(true) (false) (nil) (iota)] @constant.builtin
    (type_identifier) @type
    (field_identifier) @property
    (call_expression function: (identifier) @function)
    (function_declaration name: (identifier) @function)
    (method_declaration name: (field_identifier) @function)
    ["func" "var" "const" "type" "struct" "interface" "map" "chan" "package" "import" "if" "else" "for" "range" "switch" "case" "default" "select" "go" "defer" "return" "break" "continue" "fallthrough" "goto"] @keyword
    """

    private static let cHighlights = """
    (comment) @comment
    (string_literal) @string
    (char_literal) @string
    (system_lib_string) @string
    (number_literal) @number
    (null) @constant.builtin
    (primitive_type) @type
    (sized_type_specifier) @type
    (type_identifier) @type
    (field_identifier) @property
    (preproc_directive) @keyword
    (call_expression function: (identifier) @function)
    (function_declarator declarator: (identifier) @function)
    ["if" "else" "for" "while" "do" "switch" "case" "default" "break" "continue" "return" "goto" "struct" "union" "enum" "typedef" "static" "const" "extern" "inline" "sizeof" "volatile" "register" "unsigned" "signed"] @keyword
    """

    private static let cppHighlights = """
    (comment) @comment
    (string_literal) @string
    (raw_string_literal) @string
    (char_literal) @string
    (system_lib_string) @string
    (number_literal) @number
    (primitive_type) @type
    (type_identifier) @type
    (namespace_identifier) @type
    (field_identifier) @property
    (auto) @type
    (this) @constant.builtin
    (preproc_directive) @keyword
    (call_expression function: (identifier) @function)
    (function_declarator declarator: (identifier) @function)
    ["if" "else" "for" "while" "do" "switch" "case" "default" "break" "continue" "return" "goto" "struct" "class" "union" "enum" "typedef" "template" "typename" "namespace" "using" "public" "private" "protected" "virtual" "override" "static" "const" "constexpr" "extern" "inline" "explicit" "friend" "operator" "new" "delete" "sizeof"] @keyword
    """

    private static let rubyHighlights = """
    (comment) @comment
    (string) @string
    (bare_string) @string
    (subshell) @string
    (regex) @string
    (escape_sequence) @escape
    (integer) @number
    (float) @number
    [(true) (false) (nil)] @constant.builtin
    [(self) (super)] @keyword
    (constant) @type
    (instance_variable) @property
    (class_variable) @property
    (simple_symbol) @constant
    (hash_key_symbol) @constant
    (call method: (identifier) @function)
    (method name: (identifier) @function)
    ["def" "end" "class" "module" "if" "elsif" "else" "unless" "case" "when" "while" "until" "for" "in" "do" "begin" "rescue" "ensure" "then" "yield" "return" "and" "or" "not"] @keyword
    """

    private static let htmlHighlights = """
    (comment) @comment
    (tag_name) @keyword
    (attribute_name) @property
    (attribute_value) @string
    (doctype) @constant
    """

    private static let cssHighlights = """
    (comment) @comment
    (string_value) @string
    (integer_value) @number
    (float_value) @number
    (unit) @number
    (property_name) @property
    (attribute_name) @property
    (tag_name) @type
    (class_name) @type
    (id_name) @type
    (function_name) @function
    (color_value) @constant
    (important) @constant
    (at_keyword) @keyword
    (plain_value) @variable
    """

    private static let bashHighlights = """
    (comment) @comment
    (string) @string
    (raw_string) @string
    (heredoc_body) @string
    (variable_name) @variable
    (command_name) @function
    (file_descriptor) @number
    ["if" "then" "else" "elif" "fi" "case" "esac" "for" "while" "until" "do" "done" "in" "function" "select"] @keyword
    """

    private static let javaHighlights = """
    (line_comment) @comment
    (block_comment) @comment
    (string_literal) @string
    (character_literal) @string
    (escape_sequence) @escape
    (decimal_integer_literal) @number
    (hex_integer_literal) @number
    (octal_integer_literal) @number
    (decimal_floating_point_literal) @number
    (hex_floating_point_literal) @number
    [(true) (false) (null_literal)] @constant.builtin
    [(this) (super)] @keyword
    (type_identifier) @type
    (integral_type) @type
    (floating_point_type) @type
    (boolean_type) @type
    (void_type) @type
    (method_invocation name: (identifier) @function)
    (method_declaration name: (identifier) @function)
    (marker_annotation name: (identifier) @attribute)
    (annotation name: (identifier) @attribute)
    ["class" "interface" "enum" "extends" "implements" "import" "package" "public" "private" "protected" "static" "final" "abstract" "return" "if" "else" "for" "while" "do" "switch" "case" "default" "break" "continue" "throw" "throws" "try" "catch" "finally" "new" "instanceof" "synchronized" "volatile" "transient" "native"] @keyword
    """
}
