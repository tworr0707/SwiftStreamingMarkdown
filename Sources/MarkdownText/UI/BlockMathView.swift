//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import SwiftUI
import iosMath

#if canImport(UIKit)

struct BlockMathView: UIViewRepresentable {
  let compiled: CompiledLatex
  let color: Color
  let pointSize: CGFloat

  init(compiled: CompiledLatex, color: Color = Color.Theme.Foreground.Primary.Primary750, pointSize: CGFloat) {
    self.compiled = compiled
    self.color = color
    self.pointSize = pointSize
  }

  func makeUIView(context: Context) -> MTMathUILabel {
    let label = MTMathUILabel()
    label.mathList = compiled.mathList
    label.textColor = UIColor(color)
    label.displayErrorInline = false
    label.fontSize = pointSize
    label.setContentHuggingPriority(.defaultHigh, for: .vertical)
    return label
  }

  func updateUIView(_ uiView: MTMathUILabel, context: Context) {
    uiView.textColor = UIColor(color)
    uiView.mathList = compiled.mathList
    if uiView.fontSize != pointSize {
      uiView.fontSize = pointSize
    }
  }

  func sizeThatFits(_ proposal: ProposedViewSize, uiView: MTMathUILabel, context: Context) -> CGSize? {
    uiView.sizeToFit()
    let size = uiView.bounds.size
    // It's a known issue that MTMathUILabel may be cut off for some short statement. Manually add 1 to the height fix it.
    return CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up) + 1)
  }
}

#elseif canImport(AppKit)

struct BlockMathView: NSViewRepresentable {
  let compiled: CompiledLatex
  let color: Color
  let pointSize: CGFloat

  init(compiled: CompiledLatex, color: Color = Color.Theme.Foreground.Primary.Primary750, pointSize: CGFloat) {
    self.compiled = compiled
    self.color = color
    self.pointSize = pointSize
  }

  func makeNSView(context: Context) -> MTMathUILabel {
    let label = MTMathUILabel()
    label.mathList = compiled.mathList
    label.textColor = NSColor(color)
    label.displayErrorInline = false
    label.fontSize = pointSize
    label.setContentHuggingPriority(.defaultHigh, for: .vertical)
    return label
  }

  func updateNSView(_ nsView: MTMathUILabel, context: Context) {
    nsView.textColor = NSColor(color)
    nsView.mathList = compiled.mathList
    if nsView.fontSize != pointSize {
      nsView.fontSize = pointSize
    }
  }

  func sizeThatFits(_ proposal: ProposedViewSize, nsView: MTMathUILabel, context: Context) -> CGSize? {
    let size = nsView.intrinsicContentSize
    return CGSize(width: size.width.rounded(.up), height: size.height.rounded(.up) + 1)
  }
}

#endif
