//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import HighlightSwift

/// Highlighted text together with the exact code it represents.
struct HighlightedCode: Equatable, Sendable {
  let code: String
  let text: AttributedString
}

actor HighlightTaskManager: ObservableObject {
  /// Shared Highlight instance to avoid creating multiple JSContext/HLJS instances.
  /// Each Highlight() creates its own JSContext and evaluates highlight.min.js (~600KB).
  /// When multiple CodeBlockViews render concurrently, N separate JSContexts cause
  /// JavaScriptCore OOM crashes (COPILOT-IOS-3F9C, 3F7Z, 3FSQ).
  private static let sharedHighlight = Highlight()

  private struct Request {
    let code: String
    let language: String
    let colors: HighlightColors
    let completion: @MainActor (HighlightedCode) -> Void
  }

  private var latest: Request?
  private var isProcessing = false

  func enqueueCode(
    _ code: String,
    language: String,
    colors: HighlightColors,
    completion: @escaping @MainActor (HighlightedCode) -> Void
  ) {
    guard !Task.isCancelled else { return }
    latest = Request(code: code, language: language, colors: colors, completion: completion)
    if !isProcessing {
      Task {
        await processQueue()
      }
    }
  }

  private func processQueue() async {
    guard !isProcessing else { return }

    isProcessing = true

    while let request = latest {
      latest = nil
      if let text = await Self.highlight(request.code, language: request.language, colors: request.colors) {
        await request.completion(HighlightedCode(code: request.code, text: text))
      }
    }

    isProcessing = false
  }

  /// Uses the fence's language and detects one only when it is missing or unknown.
  static func highlight(
    _ code: String,
    language: String,
    colors: HighlightColors
  ) async -> AttributedString? {
    // An info string can carry attributes after the language, as in `swift title="A"`.
    let alias = language.split(whereSeparator: \.isWhitespace).first.map { $0.lowercased() } ?? ""
    var result: HighlightResult?
    if !alias.isEmpty {
      result = try? await sharedHighlight.request(code, mode: .languageAliasIgnoreIllegal(alias), colors: colors)
      if result?.isUndefined == true { result = nil }
    }
    if result == nil {
      result = try? await sharedHighlight.request(code, mode: .automatic, colors: colors)
    }
    guard let text = result?.attributedText else { return nil }
    return restoringOuterWhitespace(of: code, in: text)
  }

  /// The highlighter trims the code before it builds the attributed string,
  /// which would remove the first line's indentation.
  private static func restoringOuterWhitespace(of code: String, in text: AttributedString) -> AttributedString {
    let leading = String(code.prefix(while: \.isWhitespace))
    guard leading.count < code.count else { return AttributedString(code) }
    let trailing = String(code.reversed().prefix(while: \.isWhitespace).reversed())
    let rendered = String(text.characters)
    var restored = rendered.first?.isWhitespace == true ? text : AttributedString(leading) + text
    if rendered.last?.isWhitespace != true { restored += AttributedString(trailing) }
    return restored
  }
}
