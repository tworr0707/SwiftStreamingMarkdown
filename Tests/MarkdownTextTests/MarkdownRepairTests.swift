//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import HighlightSwift
import iosMath
@testable import SwiftStreamingMarkdown
import SwiftUI
import XCTest

@MainActor
final class MarkdownRepairTests: XCTestCase {

  private func render(_ text: String, literal: Bool = false) async -> RenderableDocument {
    let option = MarkdownParseOption(
      speculativeRewrite: false,
      latexMatchingRules: [.inlineSlashBracket, .blockDollar, .blockSlashBracket],
      smartPunctuation: !literal,
      singleTildeStrikethrough: !literal
    )
    let result = await MarkdownParserImpl().parse(text: text, option: option)
    return await RenderableDocument(document: result.document, config: .default)
  }

  private func paragraph(_ document: RenderableDocument) throws -> NSAttributedString {
    guard case .paragraph(_, let content) = document.renderables.first else {
      return try XCTUnwrap(nil as NSAttributedString?, "Expected a paragraph")
    }
    return content
  }

  private func font(of text: String, in content: NSAttributedString) throws -> MDFont {
    let range = (content.string as NSString).range(of: text)
    XCTAssertNotEqual(range.location, NSNotFound)
    return try XCTUnwrap(content.attribute(.font, at: range.location, effectiveRange: nil) as? MDFont)
  }

  // MARK: Literal text

  func testLiteralPunctuationIsUnchanged() async {
    let text = #"Run --verbose with "quotes"... it's 5~10 or 20~30."#
    let document = await render(text, literal: true)
    XCTAssertEqual(document.plainText, text)
  }

  func testOnlyDoubleTildeStrikesThrough() async throws {
    let content = try paragraph(await render("~one~ and ~~two~~", literal: true))
    XCTAssertEqual(content.string, "~one~ and two")
    XCTAssertNil(content.attribute(.strikethroughStyle, at: 1, effectiveRange: nil))
    XCTAssertNotNil(content.attribute(.strikethroughStyle, at: 11, effectiveRange: nil))
  }

  // MARK: Maths

  func testBlockMathRendersInQuotesAndLists() async {
    for text in ["> $$\n> x^2\n> $$", "> \\[x^2\\]", "- $$x^2$$", "1. \\[\n   x^2\n   \\]", "\\[x^2\\]."] {
      let document = await render(text)
      XCTAssertEqual(document.latexCompilationSummary.totalExpressions, 1, text)
      XCTAssertEqual(document.latexCompilationSummary.failedExpressions, 0, text)
      XCTAssertFalse(document.plainText.contains("$"), text)
    }
  }

  func testMultilineQuotedMathKeepsItsBody() async {
    let document = await render("> $$\n> a = b\n> + c\n> $$\n> after")
    guard case .blockQuote(_, let children) = document.renderables.first,
          case .latex(_, let compiled) = children.first else {
      return XCTFail("Expected quoted block math")
    }
    XCTAssertEqual(compiled.source, "a = b\n+ c")
    XCTAssertEqual(children.count, 2)
  }

  func testBlockDelimitersInsideASentenceRenderInline() async {
    let document = await render(#"The value $$x^2$$ and \[y\] here, but arr\[0\] and $$5 to $$10 stay."#)
    XCTAssertEqual(document.latexCompilationSummary.totalExpressions, 2)
    XCTAssertTrue(document.plainText.hasSuffix("here, but arr[0] and $$5 to $$10 stay."))
  }

  func testAuthoredCodeIsNeverMath() async {
    let inline = await render(#"Write `\(x^2\)` in source."#)
    XCTAssertEqual(inline.latexCompilationSummary, .empty)
    XCTAssertEqual(inline.plainText, #"Write \(x^2\) in source."#)

    let indented = await render("Example:\n\n    \\[x\\]\n    \\(y\\)\n\nThen \\(z\\).")
    XCTAssertEqual(indented.latexCompilationSummary.totalExpressions, 1)
    guard case .codeBlock(_, _, let code) = indented.renderables[1] else {
      return XCTFail("Expected indented code")
    }
    XCTAssertEqual(code, "\\[x\\]\n\\(y\\)\n")

    let listFence = await render("- ```tex\n  \\[x\\]\n  ```\n\nThen \\(z\\).")
    XCTAssertEqual(listFence.latexCompilationSummary.totalExpressions, 1)
  }

  func testOneLineBlockMathStaysInsideItsListItem() async {
    let document = await render("""
    1. **First**
       \\[a^2\\]

    2. **Second**
       $$b^2$$
    """)
    XCTAssertEqual(document.latexCompilationSummary.totalExpressions, 2)
    XCTAssertEqual(document.latexCompilationSummary.failedExpressions, 0)
    XCTAssertEqual(document.renderables.count, 1)
    guard case .orderedList = document.renderables.first else { return XCTFail("Expected one list") }
  }

  func testStrayBacktickDoesNotDisableLaterMath() async {
    let document = await render("A stray ` tick.\n\nThen \\(x^2\\).")
    XCTAssertEqual(document.latexCompilationSummary.totalExpressions, 1)
  }

  func testInlineMathSitsOnTheTextBaseline() async throws {
    let content = try paragraph(await render(#"\(\frac{a}{b}\)"#))
    let attachment = try XCTUnwrap(content.attribute(.attachment, at: 0, effectiveRange: nil) as? LatexAttachment)
    let label = MTMathUILabel()
    label.mathList = attachment.compiled.mathList
    label.fontSize = attachment.fontSize
    let bounds = LatexAttachment.baselineBounds(for: label)
    let display = try XCTUnwrap(label.displayList)
    XCTAssertGreaterThan(display.descent, 0)
    XCTAssertEqual(bounds.minY, -display.descent, accuracy: 1.1)
    XCTAssertEqual(bounds.maxY, display.ascent, accuracy: 1.1)
  }

  // MARK: Inline styles

  func testLinksAndCodeKeepSurroundingStyle() async throws {
    let document = await render("## Use `code` and [link](https://e.com)\n\n**[bold](https://e.com)** *[slant](https://e.com)* **`strong`**")
    guard case .heading(_, _, let heading) = document.renderables.first,
          case .paragraph(_, let body) = document.renderables.last else {
      return XCTFail("Expected a heading and a paragraph")
    }
    let config = MarkdownRenderConfig.default
    XCTAssertEqual(try font(of: "link", in: heading), config.headingStyle.h2Font.normal)
    XCTAssertGreaterThan(try font(of: "code", in: heading).pointSize, config.inlineStyle.codeTextFont.pointSize)
    XCTAssertEqual(try font(of: "bold", in: body), config.paragraphStyle.textFonts.bold)
    XCTAssertEqual(try font(of: "slant", in: body), config.paragraphStyle.textFonts.italic)
    #if canImport(UIKit)
    XCTAssertTrue(try font(of: "strong", in: body).fontDescriptor.symbolicTraits.contains(.traitBold))
    #else
    XCTAssertTrue(try font(of: "strong", in: body).fontDescriptor.symbolicTraits.contains(.bold))
    #endif
  }

  // MARK: Tables

  func testTableUsesSpareWidthBeforeWrapping() {
    let limits: [CGFloat] = [200, 200]
    XCTAssertEqual(TableLayout.fittedWidths(natural: [60, 500], limits: limits, available: 760), [60, 500])
    XCTAssertEqual(TableLayout.fittedWidths(natural: [60, 900], limits: limits, available: 760), [60, 700])
    XCTAssertEqual(TableLayout.fittedWidths(natural: [250, 900], limits: limits, available: 760), [250, 510])
    // A narrow viewport keeps readable columns and scrolls.
    XCTAssertEqual(TableLayout.fittedWidths(natural: [180, 900], limits: limits, available: 300), [180, 200])
  }

  func testTableCarriesAlignmentAndExportsVisibleText() async {
    let document = await render("| L | C | R |\n|:--|:-:|--:|\n| [a](https://e.com/x) | b \\| c | 1,2 |\n| short |")
    guard case .table(_, let headers, let rows, _, let alignments) = document.renderables.first else {
      return XCTFail("Expected a table")
    }
    XCTAssertEqual(alignments, [.leading, .center, .trailing])
    let content = MarkdownTableContent(headers: headers, rows: rows, alignments: alignments)
    XCTAssertTrue(content.markdown.hasPrefix("| L | C | R |\n| --- | :-: | --: |\n| a | b \\| c | 1,2 |"))
    XCTAssertTrue(content.csv.hasPrefix("L,C,R\r\na,b | c,\"1,2\"\r\nshort"))
  }

  func testDocumentShowsBuiltInTableActionsWithoutAListener() async {
    let rendered = await render("| Heading |\n| --- |\n| Value |")
    let builtIn = DocumentView(renderableDocument: rendered).frame(width: 400)
    let delegated = DocumentView(renderableDocument: rendered, listener: TableListener()).frame(width: 400)
    #if canImport(UIKit)
    let size = CGSize(width: 400, height: 1000)
    let builtInHeight = UIHostingController(rootView: builtIn).sizeThatFits(in: size).height
    let delegatedHeight = UIHostingController(rootView: delegated).sizeThatFits(in: size).height
    #else
    let builtInHeight = NSHostingView(rootView: builtIn).fittingSize.height
    let delegatedHeight = NSHostingView(rootView: delegated).fittingSize.height
    #endif
    XCTAssertGreaterThanOrEqual(builtInHeight - delegatedHeight, 32)
  }

  private struct TableListener: MarkdownListener {
    func onRender(markdown: RenderableDocument) async {}
    func onTableCopyTap(content: String) async {}
    func onTableDownloadTap(content: String) async {}
    func onContextMenuAppear(id: String, selectedContent: String) async {}
    func onContextMenuTap(id: String, selectedContent: String) async {}
    func onImageTap(image: MarkdownImage) async {}
  }

  // MARK: Lists

  func testPlainTextKeepsMarkersCheckboxesAndNesting() async {
    let document = await render("3. [x] one\n   - child\n4. two")
    XCTAssertEqual(document.plainText, "3. [x] one\n   • child\n4. two")
  }

  func testNestedContentIndentsBesideItsMarker() async throws {
    let flat = await render("1. one\n\n- child")
    let nested = await render("1. one\n   - child")
    let flatWidth = fittingWidth(flat)
    let nestedWidth = fittingWidth(nested)
    XCTAssertGreaterThan(nestedWidth, flatWidth + 15)
  }

  private func fittingWidth(_ document: RenderableDocument) -> CGFloat {
    let view = DocumentView(renderableDocument: document).fixedSize()
    #if canImport(UIKit)
    return UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 2000, height: 2000)).width
    #else
    return NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: 2000, height: 2000)).width
    #endif
  }

  // MARK: Code

  func testHighlightingKeepsIndentationAndCode() async throws {
    let code = "    return x\n  done"
    for language in ["swift", "not-a-language", ""] {
      let text = await HighlightTaskManager.highlight(code, language: language, colors: .light(.xcode))
      XCTAssertEqual(String(try XCTUnwrap(text).characters), code, language)
    }
  }

  func testHighlightingUsesTheStatedLanguage() async throws {
    // Automatic detection would colour the keyword; plain text must not.
    let code = "import Foundation\nlet value = 1"
    let plainResult = await HighlightTaskManager.highlight(code, language: "plaintext", colors: .light(.xcode))
    let swiftResult = await HighlightTaskManager.highlight(code, language: "swift", colors: .light(.xcode))
    let plain = try XCTUnwrap(plainResult)
    let swift = try XCTUnwrap(swiftResult)
    XCTAssertEqual(plain.runs.count, 1)
    XCTAssertGreaterThan(swift.runs.count, 1)
  }
}
