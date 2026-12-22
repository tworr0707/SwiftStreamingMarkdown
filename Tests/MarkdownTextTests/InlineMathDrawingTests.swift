//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

#if canImport(AppKit) && !canImport(UIKit)
import SnapshotTesting
import SwiftUI
import XCTest
@testable import SwiftStreamingMarkdown

/// Checks the pixels of a real window. An in-memory capture draws equations
/// that the window server never shows.
final class InlineMathDrawingTests: XCTestCase {
  @MainActor
  func testEveryInlineEquationIsVisible() async throws {
    let texts = [
      #"Go from \(\pi\) to \(e\), then \(\alpha\), \(-1\), \(a - b\) and \(\frac{a}{b}\) here."#,
      #"\(x\), \(n\), \(\beta\)."#
    ]
    for text in texts {
      let content = try await paragraph(text)
      let view = ParagraphNSView()
      view.frame = NSRect(x: 0, y: 0, width: 500, height: 60)
      view.setParagraphContents(ParagraphLayout(contents: content), animatedByWord: false)
      try assertEquationsVisible(in: view, text: text)
    }
  }

  @MainActor
  func testEquationsStayVisibleAfterTextGrows() async throws {
    let first = try await paragraph(#"Go from \(\pi\) to"#)
    let second = try await paragraph(#"Go from \(\pi\) to \(e\), then \(\alpha\) and on."#)
    let view = ParagraphNSView()
    view.frame = NSRect(x: 0, y: 0, width: 500, height: 60)
    view.setParagraphContents(ParagraphLayout(contents: first), animatedByWord: false)
    try assertEquationsVisible(in: view, text: "first")
    view.setParagraphContents(ParagraphLayout(contents: second), animatedByWord: false)
    try assertEquationsVisible(in: view, text: "second")
  }

  @MainActor
  private func paragraph(_ text: String) async throws -> NSAttributedString {
    let option = MarkdownParseOption(speculativeRewrite: false, latexMatchingRules: [.inlineSlashBracket])
    let result = await MarkdownParserImpl().parse(text: text, option: option)
    let document = await RenderableDocument(document: result.document, config: .default)
    guard case .paragraph(_, let content) = document.renderables.first else {
      return try XCTUnwrap(nil as NSAttributedString?, "Expected a paragraph")
    }
    return content
  }

  @MainActor
  private func assertEquationsVisible(in view: ParagraphNSView, text: String) throws {
    var captured: NSImage?
    let strategy: Snapshotting<NSView, NSImage> = .layerImage()
    strategy.snapshot(view).run { captured = $0 }
    let image = try XCTUnwrap(captured?.cgImage(forProposedRect: nil, context: nil, hints: nil))
    let bitmap = NSBitmapImageRep(cgImage: image)
    let scale = CGFloat(bitmap.pixelsWide) / view.bounds.width
    let layoutManager = try XCTUnwrap(view.layoutManager)
    let container = try XCTUnwrap(view.textContainer)
    let storage = try XCTUnwrap(view.textStorage)
    var count = 0
    storage.enumerateAttribute(.attachment, in: NSRange(location: 0, length: storage.length)) { value, range, _ in
      guard let attachment = value as? LatexAttachment else { return }
      count += 1
      let glyphs = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
      let frame = layoutManager.boundingRect(forGlyphRange: glyphs, in: container)
        .offsetBy(dx: view.textContainerOrigin.x, dy: view.textContainerOrigin.y)
      var hasInk = false
      for x in Int(frame.minX * scale)..<Int(frame.maxX * scale) {
        for y in Int(frame.minY * scale)..<Int(frame.maxY * scale)
        where (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.3 {
          hasInk = true
        }
      }
      XCTAssertTrue(hasInk, "\(attachment.compiled.source) is blank in: \(text)")
    }
    XCTAssertGreaterThan(count, 0, text)
  }
}
#endif
