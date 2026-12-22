//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import XCTest
@testable import SwiftStreamingMarkdown

final class QuotedBlockTests: XCTestCase {
  func testSelectMoreTextIncludesListItemsInQuoteOrder() async {
    let source = """
    > Before the list.
    >
    > 1. First item
    > 2. Second item
    >
    > After the list.
    """

    let document = await MarkdownParserImpl().parse(text: source)
    let rendered = await RenderableDocument(document: document, config: .default)

    XCTAssertEqual(rendered.plainText, """
    Before the list.
    1. First item
    2. Second item
    After the list.
    """)
  }

  func testQuoteKeepsSupportedChildBlocksAndOrderedListStart() async {
    let source = """
    > # Heading
    >
    > 3. Third
    > 9. Fourth
    >
    > > - [x] Done
    >
    > | Key | Value |
    > | --- | --- |
    > | Name | Test |
    """

    let document = await MarkdownParserImpl().parse(text: source)
    let rendered = await RenderableDocument(document: document, config: .default)
    guard case .blockQuote(_, let children) = rendered.renderables.first else {
      return XCTFail("Expected a quote")
    }
    XCTAssertEqual(children.count, 4)
    guard case .heading(_, _, let heading) = children.first,
          case .orderedList(_, let startIndex, let items) = children.dropFirst().first,
          case .blockQuote(_, let nested) = children.dropFirst(2).first,
          case .unorderedList(_, let tasks, _) = nested.first,
          case .table(_, _, let rows, _, _) = children.last else {
      return XCTFail("Expected the original blocks in order")
    }
    XCTAssertEqual(heading.string, "Heading")
    XCTAssertEqual(startIndex, 3)
    XCTAssertEqual(items.flatMap { $0.children.compactMap(\.plainText) }, ["Third", "Fourth"])
    // cmark-gfm leaves the task marker as text in quoted lists.
    XCTAssertEqual(tasks.flatMap { $0.children.compactMap(\.plainText) }, ["[x] Done"])
    XCTAssertEqual(rows.map { $0.map(\.string) }, [["Name", "Test"]])
  }

  func testQuotedTildeFenceKeepsLiteralMathAndResumesParsingAfterQuote() async {
    let source = #"""
    > ~~~~text
    > ~~~
    > \(x^2\)

    Outside \(y^2\).
    """#

    let document = await MarkdownParserImpl().parse(text: source)
    let rendered = await RenderableDocument(document: document, config: .default)
    guard case .blockQuote(_, let children) = rendered.renderables.first,
          case .codeBlock(_, _, let code) = children.first else {
      return XCTFail("Expected literal code inside the quote")
    }
    XCTAssertEqual(code, "~~~\n\\(x^2\\)\n")
    XCTAssertEqual(rendered.latexCompilationSummary.totalExpressions, 1)
  }

  func testMathsAndCitationTitleSurviveQuoteConversion() async {
    let source = #"""
    > \(x^2\) [9F742443](https://example.com?citationMarker=9F742443&citationTitle=Reference&citationA11yValue=Reference)
    """#
    let document = await MarkdownParserImpl().parse(text: source)
    let citationStyle = MarkdownRenderConfig.CitationConfig.default
    for citationMode in [true, false] {
      let rendered = await RenderableDocument(
        document: document,
        config: MarkdownRenderConfig(citationConfig: .init(
          isEnabled: citationMode,
          font: citationStyle.font,
          textColor: citationStyle.textColor,
          backgroundColor: citationStyle.backgroundColor
        ))
      )
      XCTAssertEqual(rendered.plainText, "x^2 Reference")
      XCTAssertEqual(rendered.latexCompilationSummary.totalExpressions, 1)
    }
  }
}
