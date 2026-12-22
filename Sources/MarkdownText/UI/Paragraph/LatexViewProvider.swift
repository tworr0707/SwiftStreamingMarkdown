//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

#if canImport(UIKit)
import iosMath
import SwiftUI
import UIKit

final class LatexViewProvider: NSTextAttachmentViewProvider {
  private let compiled: CompiledLatex?
  private let fontSize: CGFloat
  private let textColor: MDColor

  required override init(
    textAttachment attachment: NSTextAttachment,
    parentView: UIView?,
    textLayoutManager: NSTextLayoutManager?,
    location: any NSTextLocation
  ) {
    let latex = attachment as? LatexAttachment
    compiled = latex?.compiled
    fontSize = latex?.fontSize ?? Typography.base.mdFont.pointSize
    textColor = latex?.resolvedTextColor
      ?? MDColor(Color.Theme.Foreground.Primary.Primary750)
    super.init(
      textAttachment: attachment,
      parentView: parentView,
      textLayoutManager: textLayoutManager,
      location: location
    )
    tracksTextAttachmentViewBounds = true
  }

  override func loadView() {
    let label = MTMathUILabel()
    label.mathList = compiled?.mathList
    label.textColor = textColor
    label.displayErrorInline = false
    label.fontSize = fontSize
    label.setContentHuggingPriority(.defaultHigh, for: .vertical)
    view = label
  }

  override func attachmentBounds(
    for attributes: [NSAttributedString.Key: Any],
    location: any NSTextLocation,
    textContainer: NSTextContainer?,
    proposedLineFragment: CGRect,
    position: CGPoint
  ) -> CGRect {
    guard let mathLabel = view as? MTMathUILabel else { return .zero }
    return LatexAttachment.baselineBounds(for: mathLabel)
  }
}
#endif
