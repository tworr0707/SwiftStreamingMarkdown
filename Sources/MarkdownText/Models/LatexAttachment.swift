//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import iosMath
import SwiftUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

final class LatexAttachment: NSTextAttachment {
  let compiled: CompiledLatex
  let fontSize: CGFloat
  let lightTextColor: String
  let darkTextColor: String

  init(
    compiled: CompiledLatex,
    fontSize: CGFloat,
    lightTextColor: String,
    darkTextColor: String
  ) {
    self.compiled = compiled
    self.fontSize = fontSize
    self.lightTextColor = lightTextColor
    self.darkTextColor = darkTextColor
    super.init(data: Data(), ofType: UTType.data.identifier)
    #if canImport(AppKit) && !canImport(UIKit)
    allowsTextAttachmentView = false
    #endif
  }

  required init?(coder: NSCoder) {
    nil
  }

  /// The equation's frame relative to the text baseline. The label decides
  /// where its content sits, including the minimum height of short symbols.
  static func baselineBounds(for label: MTMathUILabel) -> CGRect {
    #if canImport(UIKit)
    label.sizeToFit()
    let content = label.bounds.size
    #elseif canImport(AppKit)
    let content = label.intrinsicContentSize
    #endif
    let size = CGSize(width: content.width.rounded(.up), height: content.height.rounded(.up) + 1)
    #if canImport(UIKit)
    label.bounds.size = size
    label.setNeedsLayout()
    label.layoutIfNeeded()
    #elseif canImport(AppKit)
    label.frame.size = size
    label.needsLayout = true
    label.layoutSubtreeIfNeeded()
    #endif
    return CGRect(origin: CGPoint(x: 0, y: -(label.displayList?.position.y ?? 0)), size: size)
  }

  #if canImport(AppKit) && !canImport(UIKit)
  /// The laid-out equation. `ParagraphNSView` uses TextKit 1, so macOS draws
  /// it with the text. A separate view per equation can keep a blank first
  /// draw, which hides short symbols.
  private lazy var equation: (bounds: CGRect, image: NSImage) = {
    let label = MTMathUILabel()
    label.mathList = compiled.mathList
    label.displayErrorInline = false
    label.fontSize = fontSize
    let bounds = Self.baselineBounds(for: label)
    let display = label.displayList
    let color = resolvedTextColor
    let image = NSImage(size: bounds.size, flipped: false) { _ in
      guard let context = NSGraphicsContext.current?.cgContext else { return false }
      // Resolve the dynamic colour for the appearance that is drawing.
      display?.textColor = NSColor(cgColor: color.cgColor) ?? color
      context.saveGState()
      display?.draw(context)
      context.restoreGState()
      return true
    }
    image.cacheMode = .never
    return (bounds, image)
  }()

  override func attachmentBounds(
    for textContainer: NSTextContainer?,
    proposedLineFragment lineFrag: NSRect,
    glyphPosition position: NSPoint,
    characterIndex charIndex: Int
  ) -> NSRect {
    equation.bounds
  }

  override func image(
    forBounds imageBounds: NSRect,
    textContainer: NSTextContainer?,
    characterIndex charIndex: Int
  ) -> NSImage? {
    equation.image
  }
  #endif
}

extension LatexAttachment {
  var resolvedTextColor: MDColor {
    let fallback = MDColor(Color.Theme.Foreground.Primary.Primary750)
    #if canImport(UIKit)
    guard let lightColor = UIColor(hex: lightTextColor),
          let darkColor = UIColor(hex: darkTextColor) else {
      return fallback
    }
    return UIColor { trait in
      trait.userInterfaceStyle == .dark ? darkColor : lightColor
    }
    #elseif canImport(AppKit)
    guard let lightColor = NSColor(hex: lightTextColor),
          let darkColor = NSColor(hex: darkTextColor) else {
      return fallback
    }
    return NSColor(name: nil) { appearance in
      appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? darkColor : lightColor
    }
    #endif
  }
}
