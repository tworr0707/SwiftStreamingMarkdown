//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import SwiftUI
import XCTest
@testable import SwiftStreamingMarkdown

@MainActor
final class BlockQuoteViewTests: XCTestCase {
  func testQuoteRailRemainsVisibleAtEachNestingLevel() async throws {
    let depthSequences = [
      [0], [0, 1], [0, 1, 0, 1], [0, 1, 0],
      [0, 1, 2, 1, 0], [0, 1, 2, 3], [0, 1, 0, 1, 2, 1, 2, 3, 2, 1, 0]
    ]

    for depths in depthSequences {
      let source = depths.enumerated().map { index, depth in
        let paragraph = String(repeating: "> ", count: depth + 1) + "Level \(depth)"
        guard index > 0 else { return paragraph }
        let blank = String(repeating: "> ", count: min(depth, depths[index - 1]) + 1)
        return blank + "\n" + paragraph
      }.joined(separator: "\n")
      let document = await MarkdownParserImpl().parse(text: source)
      let renderable = await RenderableDocument(document: document, config: .default)
      XCTAssertEqual(renderable.plainText, depths.map { "Level \($0)" }.joined(separator: "\n"))

      for scheme in [ColorScheme.light, .dark] {
        let railSwatch = Rectangle()
          .fill(Color.Theme.Stroke.Muted.Muted300)
          .frame(width: 1, height: 1)
          .environment(\.colorScheme, scheme)
        let (swatch, _) = try pixels(of: railSwatch)
        let view = DocumentView(renderableDocument: renderable)
          .frame(width: 270, alignment: .leading)
          .background(scheme == .light ? Color.white : Color.black)
          .environment(\.colorScheme, scheme)
        let (image, width) = try pixels(of: view)

        for depth in Set(depths) {
          let x = depth * 11 + 1
          let stride = width * 4
          let matches = Swift.stride(from: x * 4, to: image.count, by: stride).contains { offset in
            zip(image[offset..<(offset + 3)], swatch.prefix(3)).allSatisfy {
              abs(Int($0) - Int($1)) <= 2
            }
          }
          XCTAssertTrue(matches, "Missing quote rail at depth \(depth) for \(depths) in \(scheme)")
        }
      }
    }
  }

  private func pixels(of view: some View) throws -> (bytes: [UInt8], width: Int) {
    let renderer = ImageRenderer(content: view)
    let image = try XCTUnwrap(renderer.cgImage)
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    try bytes.withUnsafeMutableBytes { buffer in
      let context = try XCTUnwrap(CGContext(
        data: buffer.baseAddress,
        width: image.width,
        height: image.height,
        bitsPerComponent: 8,
        bytesPerRow: image.width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
      ))
      context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return (bytes, image.width)
  }
}
