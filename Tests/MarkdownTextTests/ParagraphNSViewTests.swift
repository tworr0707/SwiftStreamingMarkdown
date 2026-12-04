//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

#if canImport(AppKit)
import AppKit
@testable import SwiftStreamingMarkdown
import Testing

@Suite("ParagraphNSView Measurement Tests")
@MainActor
struct ParagraphNSViewTests {

  /// Regression: a paragraph is often measured before SwiftUI has given the view a frame
  /// (e.g. during a navigation transition). Measuring through the view's own text container
  /// used to return a zero height in that state because `widthTracksTextView` forces the
  /// container width to follow the frame width (0), collapsing the paragraph. Measurement
  /// must instead honor the requested width regardless of the view's frame.
  @Test("Measures a non-zero, width-dependent height without a frame")
  func measuresHeightWithoutFrame() {
    let view = ParagraphNSView()
    let longText = String(repeating: "word ", count: 200)
    view.setParagraphContents(ParagraphLayout(contents: NSAttributedString(string: longText)), animatedByWord: false)

    let narrow = view.measureSize(fittingWidth: 200)
    let wide = view.measureSize(fittingWidth: 1000)

    #expect(narrow.height > 0, "Wrapping content must have a non-zero height even without a frame")
    #expect(wide.height > 0, "Wrapping content must have a non-zero height even without a frame")
    #expect(
      narrow.height > wide.height,
      "A narrower width must wrap to more lines and therefore be taller, proving the requested width is honored"
    )
  }

  @Test("Empty content measures as zero")
  func measuresEmptyContentAsZero() {
    let view = ParagraphNSView()
    view.setParagraphContents(ParagraphLayout(contents: NSAttributedString()), animatedByWord: false)

    #expect(view.measureSize(fittingWidth: 400) == .zero)
  }

  @Test("A retained view measures the incoming paragraph in either callback order")
  func measuresIncomingParagraphBeforeInstallingIt() {
    let sentence = "Each update gives the visible paragraph more text. "
    let oldText = paragraph(String(repeating: sentence, count: 5))
    let newText = paragraph(String(repeating: sentence, count: 8))
    let width: CGFloat = 724
    let coordinator = ParagraphView.Coordinator()
    let view = ParagraphNSView()
    let oldParagraph = ParagraphView(contents: oldText, lineSpacing: 5)
    let newParagraph = ParagraphView(contents: newText, lineSpacing: 5)
    view.setParagraphContents(oldParagraph.layout(coordinator: coordinator), animatedByWord: false)
    let oldHeight = oldParagraph.fittingSize(width: width, coordinator: coordinator).height

    let beforeInstall = newParagraph.fittingSize(width: width, coordinator: coordinator)
    #expect(view.string == oldText.string)
    view.setParagraphContents(newParagraph.layout(coordinator: coordinator), animatedByWord: false)
    let afterInstall = newParagraph.fittingSize(width: width, coordinator: coordinator)
    let installedSize = view.measureSize(fittingWidth: width)

    #expect(view.string == newText.string)
    #expect(installedSize.height > oldHeight)
    #expect(beforeInstall == installedSize)
    #expect(afterInstall == installedSize)

    let narrower = newParagraph.fittingSize(width: 400, coordinator: coordinator)
    #expect(narrower.height > installedSize.height)
    #expect(narrower == view.measureSize(fittingWidth: 400))
  }

  @Test("An inline attachment contributes to the first measurement")
  func measuresInlineAttachmentBeforeInstallingIt() {
    let width: CGFloat = 300
    let text = paragraph("Inline")
    let coordinator = ParagraphView.Coordinator()
    let view = ParagraphNSView()
    let oldParagraph = ParagraphView(contents: text)
    view.setParagraphContents(oldParagraph.layout(coordinator: coordinator), animatedByWord: false)
    let oldHeight = oldParagraph.fittingSize(width: width, coordinator: coordinator).height

    let attachment = NSTextAttachment()
    attachment.attachmentCell = NSTextAttachmentCell(imageCell: NSImage(size: NSSize(width: 40, height: 48)))
    let attachedText = NSMutableAttributedString(attributedString: text)
    attachedText.append(NSAttributedString(attachment: attachment))
    let newParagraph = ParagraphView(contents: attachedText)
    let measured = newParagraph.fittingSize(width: width, coordinator: coordinator)
    #expect(view.string == text.string)

    view.setParagraphContents(newParagraph.layout(coordinator: coordinator), animatedByWord: false)
    #expect(measured.height > oldHeight)
    #expect(measured == view.measureSize(fittingWidth: width))
  }

  private func paragraph(_ text: String) -> NSMutableAttributedString {
    NSMutableAttributedString(
      string: text.trimmingCharacters(in: .whitespaces),
      attributes: [.font: NSFont.systemFont(ofSize: 15, weight: .medium)]
    )
  }
}
#endif
