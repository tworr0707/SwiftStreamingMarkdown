//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import HighlightSwift
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct CodeBlockView: View {

  @Environment(\.markdownConfig) private var config: MarkdownRenderConfig
  @Environment(\.colorScheme) private var colorScheme

  let language: String
  let code: String
  let onCodeCopied: (() -> Void)?

  @State var copied: Bool = false
  @State private var highlighted: (style: HighlightStyle, result: HighlightedCode)?

  private struct HighlightStyle: Equatable {
    let language: String
    let theme: CodeBlockConfig.Theme
    let scheme: ColorScheme
  }

  private struct HighlightRequest: Equatable {
    let code: String
    let style: HighlightStyle
  }

  private var highlightStyle: HighlightStyle {
    HighlightStyle(language: language, theme: config.codeBlockConfig.theme, scheme: colorScheme)
  }
  @StateObject private var taskManager: HighlightTaskManager = HighlightTaskManager()

  init(language: String, code: String, onCodeCopied: (() -> Void)? = nil) {
    self.language = language
    self.code = code
    self.onCodeCopied = onCodeCopied
  }

  /// The parser keeps the newline before the closing fence. Showing it would
  /// add a blank line until highlighting finishes.
  private var displayCode: String { Self.trimmed(code) }

  private static func trimmed(_ code: String) -> String {
    code.hasSuffix("\n") ? String(code.dropLast()) : code
  }

  /// Highlighted text only for the current code. While code streams in, the
  /// new tail stays plain until its own highlighting is ready.
  private var displayText: AttributedString {
    guard let highlighted, highlighted.style == highlightStyle,
          displayCode.hasPrefix(highlighted.result.code) else {
      return AttributedString(displayCode)
    }
    let result = highlighted.result
    return result.text + AttributedString(String(displayCode.dropFirst(result.code.count)))
  }

  private func updateHighlight(_ request: HighlightRequest) async {
    let style = request.style
    let colors = style.theme.highlightColors(for: style.scheme)
    await taskManager.enqueueCode(request.code, language: style.language, colors: colors) { result in
      highlighted = (style, result)
    }
  }

  private var backgroundColor: Color? {
    config.codeBlockConfig.backgroundColor
  }

  private var foregroundColor: Color {
    config.codeBlockConfig.foregroundColor ?? Color.Static.Stone.Stone350
  }

  @ViewBuilder
  var codeblock: some View {
    ScrollView(.horizontal) {
      HStack(alignment: .top) {
        if #available(iOS 16.1, *) {  // Minimum version for HighlightSwift
          Text(displayText)
            .font(config.codeBlockConfig.codeTextFonts)
            .transition(.opacity)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
          Text(displayCode)
            .font(config.codeBlockConfig.codeTextFonts)
            .foregroundStyle(Color.Theme.Component.CodeBlock.Foreground.FunctionParameter)
            .transition(.opacity)
        }
      }
      .markdownHorizontalScrollContent()

    }
    .markdownHorizontalScrollViewport()
    .transaction { transaction in
      // The horizontal scrollView resizing animation was causing the code block to animate
      // all janky.
      transaction.animation = nil
    }
    .padding(16)
  }

  var body: some View {
    let request = HighlightRequest(code: displayCode, style: highlightStyle)
    VStack(spacing: 0) {
      HStack(alignment: .top) {
        Text(language)
          .font(config.codeBlockConfig.chromeTextFonts)
          .foregroundStyle(foregroundColor)
        Spacer()
        Button {
          copied = performCodeBlockCopy(
            code: code,
            write: { MarkdownClipboard.write($0) },
            onCodeCopied: onCodeCopied
          )
        } label: {
          HStack(alignment: .firstTextBaseline, spacing: 6.0) {
            Image("copyIcon14", bundle: .module)
              .renderingMode(.template)
              .foregroundStyle(foregroundColor)
              .accessibilityHidden(true)
            Text(copied ? String.codeCopiedLabel : String.codeCopyLabel)
              .font(config.codeBlockConfig.chromeTextFonts)
              .foregroundStyle(foregroundColor)
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(copied ? String.codeCopiedLabel : String.codeCopyLabel))
      }.frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
          backgroundColor
            .clipShape(.rect(
              topLeadingRadius: 20,
              bottomLeadingRadius: 0,
              bottomTrailingRadius: 0,
              topTrailingRadius: 20
            ))
        )
      codeblock
        .fixedSize(horizontal: false, vertical: true)
        .scrollIndicators(.automatic)
        .if(backgroundColor != nil, content: { view in
          let color = backgroundColor ?? Color.clear
          return view.background(color
            .clipShape(.rect(
              topLeadingRadius: 0,
              bottomLeadingRadius: 20,
              bottomTrailingRadius: 20,
              topTrailingRadius: 0
            ))
          )
        })
    }.onChange(of: copied, perform: { isCopied in
      if isCopied {
        Task {
          try await Task.sleep(seconds: 3)
          copied = false
        }
      }
    })
    .task(id: request) {
      await updateHighlight(request)
    }
  }
}

func performCodeBlockCopy(
  code: String,
  write: (String) -> Bool,
  onCodeCopied: (() -> Void)?
) -> Bool {
  guard write(code) else { return false }
  onCodeCopied?()
  return true
}

#if DEBUG

#Preview {
  return LazyVStack {
    Spacer()
    CodeBlockView(language: "Python", code: "import random\n\ndef generate_and_add_numbers(num_numbers):\n    # Generate a list of random numbers random_numbers\n    random_numbers = [random.randint(1, 100) for _ in range(num_numbers)]\n\n\n    # Add the numbers together\n    sum_of_numbers = sum(random_numbers)\n\n    return random_numbers, sum_of_numbers\n\n# Example: Generate 5 random numbers and add them together\nnum_numbers = 5\nrandom_numbers, sum_of_numbers = generate_and_add_numbers(num_numbers)\nprint(f\"Generated numbers: {random_numbers}\")\nprint(f\"Sum of numbers: {sum_of_numbers}\")")
    Spacer()
  }.padding(24)
}

#endif
