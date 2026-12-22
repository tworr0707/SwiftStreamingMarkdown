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
  }

  required init?(coder: NSCoder) {
    nil
  }

  /// The equation's frame relative to the text baseline. `MTMathUILabel`
  /// centres its content vertically, so the spare height is split evenly.
  static func baselineBounds(for label: MTMathUILabel) -> CGRect {
    #if canImport(UIKit)
    label.sizeToFit()
    let size = label.bounds.size
    label.layoutIfNeeded()
    #elseif canImport(AppKit)
    let size = label.intrinsicContentSize
    label.frame.size = size
    label.layoutSubtreeIfNeeded()
    #endif
    let height = size.height.rounded(.up) + 1
    let descent = label.displayList?.descent ?? 0
    return CGRect(x: 0, y: -(descent + (height - size.height) / 2), width: size.width.rounded(.up), height: height)
  }

  #if canImport(AppKit) && !canImport(UIKit)
  private lazy var textKit1Bounds: CGRect = {
    let label = MTMathUILabel()
    label.mathList = compiled.mathList
    label.displayErrorInline = false
    label.fontSize = fontSize
    return Self.baselineBounds(for: label)
  }()

  /// `ParagraphNSView` lays text out with `NSLayoutManager`, which asks the
  /// attachment for its bounds instead of the view provider.
  override func attachmentBounds(
    for textContainer: NSTextContainer?,
    proposedLineFragment lineFrag: NSRect,
    glyphPosition position: NSPoint,
    characterIndex charIndex: Int
  ) -> NSRect {
    textKit1Bounds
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
