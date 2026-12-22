//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import SwiftUI

struct BlockView: View {

  @Environment(\.markdownConfig) var config: MarkdownRenderConfig

  let renderables: [MarkdownRenderable]
  let spacing: CGFloat?

  init(renderables: [MarkdownRenderable], spacing: CGFloat? = nil) {
    self.renderables = renderables
    self.spacing = spacing
  }

  var body: some View {
    VStack(alignment: .leading, spacing: spacing ?? config.blockSpacing) {
      ForEach(renderables) { renderable in
        SingleBlockView(renderable: renderable)
      }
    }
  }
}

struct SingleBlockView: View {

  @Environment(\.markdownConfig) var config: MarkdownRenderConfig

  let renderable: MarkdownRenderable

  init(renderable: MarkdownRenderable) {
    self.renderable = renderable
  }

  var body: some View {
    Group {
      switch renderable {
      case .heading(_, _, let contents):
        ParagraphView(contents: contents)
          .transition(.opacity)
          .accessibilityAddTraits(.isHeader)
      case .paragraph(_, let contents):
        ParagraphView(contents: contents, lineSpacing: 5)
          .fixedSize(horizontal: false, vertical: true)
          .transition(.opacity)
      case .latex(_, let compiled):
        ScrollView(.horizontal) {
          HStack(spacing: 0) {
            BlockMathView(compiled: compiled, color: config.paragraphStyle.textColor,
                          pointSize: config.paragraphStyle.textFonts.normal.pointSize)
              .fixedSize()
            Spacer()
          }
          .markdownHorizontalScrollContent()
        }
        .markdownHorizontalScrollViewport(overflowHint: "Scroll to see full equation")
        .fixedSize(horizontal: false, vertical: true)
      case .orderedList(_, let startIndex, let items):
        OrderedListView(items: items, startIndex: startIndex)
      case .unorderedList(_, let items, let nestedLevel):
        UnorderedListView(items: items, nestedLevel: nestedLevel)
      case .codeBlock(_, let language, let code):
        CodeBlockView(language: language ?? "",
                      code: code)
      case .thematicBreak:
        ThematicBreakView()
      case .table(_, let headers, let rows, let rawMarkdown, let alignments):
        TableView(headings: headers,
                  rows: rows,
                  rawMarkdown: rawMarkdown,
                  alignments: alignments)
      case .blockQuote(_, let children):
        BlockQuoteView(children: children)
      case .image(let id, let data):
        BlockImageView(data: data)
          .id(id)
      }
    }
  }
}
