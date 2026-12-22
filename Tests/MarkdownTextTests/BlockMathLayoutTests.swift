//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

@testable import SwiftStreamingMarkdown
import SwiftUI
import XCTest
import iosMath
#if canImport(UIKit)
import UIKit
private typealias PlatformView = UIView
#elseif canImport(AppKit)
import AppKit
private typealias PlatformView = NSView
#endif

@MainActor
final class BlockMathLayoutTests: XCTestCase {
  private let equation = #"\text{surprise}=-\ln(\text{probability assigned to the actual token})"#

  func testBlockEquationUsesConfiguredFontAndUpdatesMountedLabel() async throws {
    let fixture = try Fixture(equation: equation, pointSize: 15, width: 320)
    defer { fixture.close() }
    try await fixture.settle()
    let label = try XCTUnwrap(fixture.mathLabel)
    XCTAssertEqual(label.fontSize, 15)
    XCTAssertTrue(label.latex?.hasSuffix("token})") == true)
    let originalWidth = label.intrinsicContentSize.width

    fixture.update(pointSize: 30, width: 320)
    try await fixture.settle()
    let updated = try XCTUnwrap(fixture.mathLabel)
    XCTAssertTrue(updated === label, "A size change must update the mounted native equation")
    XCTAssertEqual(updated.fontSize, 30)
    XCTAssertGreaterThan(updated.intrinsicContentSize.width, originalWidth * 1.5)
  }

  func testOverflowHintReservesSpaceOnlyForAnOverflowingEquation() async throws {
    let fixture = try Fixture(equation: equation, pointSize: 15, width: 1000)
    defer { fixture.close() }
    try await fixture.settle()
    let fittedHeight = fixture.contentHeight

    fixture.update(pointSize: 15, width: 220)
    try await fixture.settle()
    XCTAssertGreaterThan(fixture.contentHeight, fittedHeight + 8,
                         "An overflowing equation needs a persistent hint below its viewport")

    fixture.update(pointSize: 15, width: 1000)
    try await fixture.settle()
    XCTAssertEqual(fixture.contentHeight, fittedHeight, accuracy: 1,
                   "The hint must disappear when the complete equation fits")
  }

  func testQuotedFractionUsesItsFullIntrinsicSize() async throws {
    let fixture = try Fixture(equation: #"\frac{a}{b}"#, pointSize: 15, width: 320, quoted: true)
    defer { fixture.close() }
    try await fixture.settle()
    let label = try XCTUnwrap(fixture.mathLabel)
    XCTAssertGreaterThanOrEqual(label.bounds.height + 0.5, label.intrinsicContentSize.height)
    XCTAssertGreaterThanOrEqual(label.bounds.width + 0.5, label.intrinsicContentSize.width)
  }

  private struct Content: View {
    let document: RenderableDocument
    let pointSize: CGFloat
    let width: CGFloat

    var body: some View {
      let font = MDFont.systemFont(ofSize: pointSize)
      let fonts = TextFonts(normal: font, italic: font, bold: font, boldItalic: font,
                            preferredLetterSpacing: nil, preferredLineHeight: nil)
      let config = MarkdownRenderConfig.default.withParagraphStyle(
        value: .init(textFonts: fonts, textColor: .primary))
      DocumentView(renderableDocument: document, config: config)
        .frame(width: width, alignment: .leading)
    }
  }

  @MainActor
  private final class Fixture {
    let document: RenderableDocument
    #if canImport(UIKit)
    let host: UIHostingController<Content>
    let window: UIWindow
    #elseif canImport(AppKit)
    let host: NSHostingView<Content>
    let window: NSWindow
    #endif
    private var width: CGFloat

    init(equation: String, pointSize: CGFloat, width: CGFloat, quoted: Bool = false) throws {
      let compiled = try CompiledLatex.compile(equation).get()
      let math = MarkdownRenderable.latex(id: "equation", content: compiled)
      document = RenderableDocument(renderables: quoted ? [.blockQuote(id: "quote", children: [math])] : [math])
      self.width = width
      let content = Content(document: document, pointSize: pointSize, width: width)
      #if canImport(UIKit)
      host = UIHostingController(rootView: content)
      window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 400))
      window.rootViewController = host
      window.makeKeyAndVisible()
      #elseif canImport(AppKit)
      _ = NSApplication.shared
      host = NSHostingView(rootView: content)
      window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: 400),
                        styleMask: [.borderless], backing: .buffered, defer: false)
      window.isReleasedWhenClosed = false
      window.contentView = host
      window.orderFront(nil)
      #endif
    }

    func update(pointSize: CGFloat, width: CGFloat) {
      self.width = width
      host.rootView = Content(document: document, pointSize: pointSize, width: width)
    }

    func settle() async throws {
      try await Task.sleep(for: .milliseconds(100))
      #if canImport(UIKit)
      host.view.layoutIfNeeded()
      #elseif canImport(AppKit)
      host.layoutSubtreeIfNeeded()
      #endif
    }

    var contentHeight: CGFloat {
      #if canImport(UIKit)
      host.sizeThatFits(in: CGSize(width: width, height: 1000)).height
      #elseif canImport(AppKit)
      host.fittingSize.height
      #endif
    }

    var mathLabel: MTMathUILabel? {
      #if canImport(UIKit)
      findLabel(in: host.view)
      #elseif canImport(AppKit)
      findLabel(in: host)
      #endif
    }

    private func findLabel(in view: PlatformView) -> MTMathUILabel? {
      if let label = view as? MTMathUILabel { return label }
      return view.subviews.lazy.compactMap { self.findLabel(in: $0) }.first
    }

    func close() {
      #if canImport(UIKit)
      window.isHidden = true
      window.rootViewController = nil
      #elseif canImport(AppKit)
      window.close()
      #endif
    }
  }
}
