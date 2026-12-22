//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import Markdown

/// Converts supported math delimiters into Markdown nodes without changing the
/// TeX body. Compilation happens later, exactly once, when renderables are built.
protocol LaTexPreProcessor {
  func process(input: String, matchingRules: [MarkdownParseOption.LatexMatching]) -> String
}

extension LaTexPreProcessor {
  func process(input: String) -> String {
    process(input: input, matchingRules: MarkdownParseOption.LatexMatching.allCases)
  }
}

final class LaTexPreProcessorImpl: LaTexPreProcessor {
  static let blockSlashLanguage = "blockmath-square"
  static let blockDollarLanguage = "blockmath-dollar"

  /// Marks inline code that this preprocessor generated. A private-use scalar
  /// keeps an author's own code, such as `` `\(x\)` ``, from rendering as math.
  static let inlineMathMarker = "\u{F5A7}"

  /// The inline delimiters whose generated code spans the renderer compiles.
  static let inlineDelimiters: [(opening: String, closing: String)] = [
    ("\\(", "\\)"), ("\\[", "\\]"), ("$$", "$$"), ("$", "$")
  ]

  // A block may follow quote markers and one list marker. The body cannot
  // contain another delimiter, so two separate equations never merge.
  private static let blockPrefix = #"((?:\h*>)*\h*(?:(?:[-*+]|\d{1,9}[.)])\h+)?)"#
  private static let slashBlock = try! NSRegularExpression(
    pattern: "(?ms)^" + blockPrefix + #"\\\[((?:(?!\\\]).)+?)\\\]([.,;:]?)\h*$"#
  )
  private static let dollarBlock = try! NSRegularExpression(
    pattern: "(?ms)^" + blockPrefix + #"\$\$((?:(?!\$\$).)+?)\$\$([.,;:]?)\h*$"#
  )

  func process(input: String, matchingRules: [MarkdownParseOption.LatexMatching]) -> String {
    let rules = Set(matchingRules)
    guard Self.mightContainMath(input, rules: rules) else { return input }
    return transformOutsideCodeBlocks(input) { segment in
      processSegment(segment, rules: rules)
    }
  }

  private static func mightContainMath(
    _ input: String,
    rules: Set<MarkdownParseOption.LatexMatching>
  ) -> Bool {
    rules.contains { rule in
      switch rule {
      case .inlineSlashBracket: input.contains("\\(")
      case .blockSlashBracket: input.contains("\\[")
      case .inlineDollar: input.contains("$")
      case .blockDollar: input.contains("$$")
      }
    }
  }

  /// The Markdown parser decides which lines are code. It handles fences on
  /// list markers, quoted fences and indented code without a second scanner.
  private func transformOutsideCodeBlocks(
    _ input: String,
    transform: (String) -> String
  ) -> String {
    let lines = input.components(separatedBy: "\n")
    let codeLines = Self.codeBlockLines(in: Document(parsing: input, options: [.disableSmartOpts]))
    guard !codeLines.isEmpty else { return transform(input) }
    var output: [String] = []
    var ordinary: [String] = []
    for (index, line) in lines.enumerated() {
      if codeLines.contains(index + 1) {
        if !ordinary.isEmpty {
          output.append(transform(ordinary.joined(separator: "\n")))
          ordinary.removeAll(keepingCapacity: true)
        }
        output.append(line)
      } else {
        ordinary.append(line)
      }
    }
    if !ordinary.isEmpty { output.append(transform(ordinary.joined(separator: "\n"))) }
    return output.joined(separator: "\n")
  }

  private static func codeBlockLines(in markup: Markup) -> IndexSet {
    var lines = IndexSet()
    if markup is CodeBlock, let range = markup.range {
      // An indented block ends at column 1 of the line after its last line.
      let last = range.upperBound.column <= 1 ? range.upperBound.line - 1 : range.upperBound.line
      if last >= range.lowerBound.line { lines.insert(integersIn: range.lowerBound.line...last) }
    }
    for child in markup.children where child is BlockMarkup {
      lines.formUnion(codeBlockLines(in: child))
    }
    return lines
  }

  private func processSegment(
    _ input: String,
    rules: Set<MarkdownParseOption.LatexMatching>
  ) -> String {
    let source = input as NSString
    let entire = NSRange(location: 0, length: source.length)
    var blocks: [(match: NSTextCheckingResult, language: String)] = []
    if rules.contains(.blockSlashBracket) {
      blocks += Self.slashBlock.matches(in: input, range: entire).map { ($0, Self.blockSlashLanguage) }
    }
    if rules.contains(.blockDollar) {
      blocks += Self.dollarBlock.matches(in: input, range: entire).map { ($0, Self.blockDollarLanguage) }
    }
    blocks.sort { $0.match.range.location < $1.match.range.location }

    var output = ""
    var cursor = 0
    for (match, language) in blocks where match.range.location >= cursor {
      output += processInlineMath(
        source.substring(with: NSRange(location: cursor, length: match.range.location - cursor)),
        rules: rules
      )
      output += fencedBlock(match, in: source, language: language)
      cursor = NSMaxRange(match.range)
    }
    return output + processInlineMath(source.substring(from: cursor), rules: rules)
  }

  private func fencedBlock(
    _ match: NSTextCheckingResult,
    in source: NSString,
    language: String
  ) -> String {
    let prefix = source.substring(with: match.range(at: 1))
    let quoteDepth = prefix.filter { $0 == ">" }.count
    let continuation = String(prefix.map { $0 == ">" || $0.isWhitespace ? $0 : " " })
    let expression = trimmingDelimiterLines(source.substring(with: match.range(at: 2)))
    let punctuation = source.substring(with: match.range(at: 3))
    let body = (expression + punctuation).components(separatedBy: "\n").enumerated().map { index, line in
      // A body that starts beside its delimiter has no container prefix yet.
      let isFirstInline = index == 0 && source.substring(with: match.range(at: 2)).hasPrefix(line)
      if quoteDepth > 0 {
        return continuation + (isFirstInline ? line : removingQuoteMarkers(from: line, depth: quoteDepth))
      }
      // A line with less indentation than its fence would end a list item.
      let indentation = line.prefix(while: \.isWhitespace).count
      return indentation < continuation.count ? continuation + line.dropFirst(indentation) : line
    }
    return "\(prefix)```\(language)\n\(body.joined(separator: "\n"))\n\(continuation)```"
  }

  private func removingQuoteMarkers(from line: String, depth: Int) -> String {
    var body = line[...]
    for _ in 0..<depth {
      let candidate = body.drop(while: { $0 == " " })
      guard candidate.first == ">" else { break }
      body = candidate.dropFirst()
      if body.first == " " { body = body.dropFirst() }
    }
    return String(body)
  }

  /// Removes only the otherwise-empty line fragments occupied by the opening
  /// and closing delimiters. Whitespace within the TeX body is preserved.
  private func trimmingDelimiterLines(_ expression: String) -> String {
    var lines = expression.components(separatedBy: "\n")
    if lines.first?.allSatisfy({ $0.isWhitespace }) == true {
      lines.removeFirst()
    }
    if lines.count > 1, lines.last?.allSatisfy({ $0.isWhitespace || $0 == ">" }) == true {
      lines.removeLast()
    }
    return lines.joined(separator: "\n")
  }

  private func processInlineMath(
    _ input: String,
    rules: Set<MarkdownParseOption.LatexMatching>
  ) -> String {
    var output = ""
    var cursor = input.startIndex

    while cursor < input.endIndex {
      if input[cursor] == "`" {
        let markerEnd = runEnd(of: "`", from: cursor, in: input)
        // A code span cannot cross a blank line, so an unmatched backtick
        // leaves only its own paragraph literal.
        let paragraphEnd = input.range(of: #"\n[ \t>]*\n"#, options: .regularExpression, range: markerEnd..<input.endIndex)?
          .lowerBound ?? input.endIndex
        let length = input.distance(from: cursor, to: markerEnd)
        let end = closingRunEnd(length: length, from: markerEnd, to: paragraphEnd, in: input) ?? paragraphEnd
        output += String(input[cursor..<end])
        cursor = end
        continue
      }

      if rules.contains(.inlineSlashBracket),
         let match = inlineMatch(opening: "\\(", closing: "\\)", at: cursor, in: input) {
        output += inlineCode("\\(\(match.body)\\)")
        cursor = match.end
        continue
      }

      // Block delimiters inside a sentence render as inline math. Prose such
      // as `\[optional\]` or `$$5 to $$10` stays literal.
      if rules.contains(.blockSlashBracket),
         let match = inlineMatch(opening: "\\[", closing: "\\]", at: cursor, in: input),
         looksLikeMath(match.body) {
        output += inlineCode("\\[\(match.body)\\]")
        cursor = match.end
        continue
      }
      if rules.contains(.blockDollar),
         let match = inlineMatch(opening: "$$", closing: "$$", at: cursor, in: input),
         looksLikeMath(match.body) {
        output += inlineCode("$$\(match.body)$$")
        cursor = match.end
        continue
      }

      if rules.contains(.inlineDollar), input[cursor] == "$",
         !isEscaped(cursor, in: input), !input[cursor...].hasPrefix("$$"),
         let match = matchingDollar(from: cursor, in: input) {
        let bodyStart = input.index(after: cursor)
        let body = String(input[bodyStart..<match])
        if looksLikeMath(body) {
          output += inlineCode("$\(body)$")
          cursor = input.index(after: match)
          continue
        }
      }

      output.append(input[cursor])
      cursor = input.index(after: cursor)
    }
    return output
  }

  private func inlineMatch(
    opening: String,
    closing: String,
    at start: String.Index,
    in input: String
  ) -> (body: String, end: String.Index)? {
    guard input[start...].hasPrefix(opening), !isEscaped(start, in: input) else { return nil }
    let bodyStart = input.index(start, offsetBy: opening.count)
    var index = bodyStart
    while index < input.endIndex, input[index] != "\n" {
      if index > bodyStart, input[index...].hasPrefix(closing), !isEscaped(index, in: input) {
        return (String(input[bodyStart..<index]), input.index(index, offsetBy: closing.count))
      }
      index = input.index(after: index)
    }
    return nil
  }

  private func closingRunEnd(
    length: Int,
    from start: String.Index,
    to limit: String.Index,
    in input: String
  ) -> String.Index? {
    var index = start
    while index < limit {
      guard input[index] == "`" else {
        index = input.index(after: index)
        continue
      }
      let end = runEnd(of: "`", from: index, in: input)
      if input.distance(from: index, to: end) == length { return end }
      index = end
    }
    return nil
  }

  private func inlineCode(_ expression: String) -> String {
    let content = Self.inlineMathMarker + expression
    var longestRun = 0
    var index = content.startIndex
    while index < content.endIndex {
      if content[index] == "`" {
        let end = runEnd(of: "`", from: index, in: content)
        longestRun = max(longestRun, content.distance(from: index, to: end))
        index = end
      } else {
        index = content.index(after: index)
      }
    }
    let delimiter = String(repeating: "`", count: longestRun + 1)
    let padding = content.hasPrefix("`") || content.hasSuffix("`") ? " " : ""
    return "\(delimiter)\(padding)\(content)\(padding)\(delimiter)"
  }

  private func matchingDollar(from opening: String.Index, in input: String) -> String.Index? {
    var index = input.index(after: opening)
    while index < input.endIndex, input[index] != "\n" {
      if input[index] == "$", !isEscaped(index, in: input),
         !input[index...].hasPrefix("$$") {
        return index
      }
      index = input.index(after: index)
    }
    return nil
  }

  private func looksLikeMath(_ expression: String) -> Bool {
    let trimmed = expression.trimmingCharacters(in: .whitespaces)
    guard !trimmed.isEmpty, !trimmed.contains("  ") else { return false }
    if trimmed.range(of: #"^[£€$]?\d+(?:[.,]\d+)?$"#, options: .regularExpression) != nil {
      return false
    }
    if trimmed.count == 1, trimmed.first?.isLetter == true { return true }
    return trimmed.contains(where: { "\\^_=+−*/{}[]()<>|".contains($0) })
      || trimmed.range(
        of: #"\b(?:sin|cos|tan|log|ln|exp|lim|max|min)\b"#,
        options: .regularExpression
      ) != nil
  }

  private func runEnd(
    of character: Character,
    from start: String.Index,
    in input: String
  ) -> String.Index {
    var index = start
    while index < input.endIndex, input[index] == character {
      index = input.index(after: index)
    }
    return index
  }

  private func isEscaped(_ index: String.Index, in input: String) -> Bool {
    var cursor = index
    var count = 0
    while cursor > input.startIndex {
      let previous = input.index(before: cursor)
      guard input[previous] == "\\" else { break }
      count += 1
      cursor = previous
    }
    return count.isMultiple(of: 2) == false
  }
}
