//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import SwiftUI

/// One list item: its marker, with every child block in a single column beside
/// it. Nested lists, later paragraphs and code blocks therefore indent with the
/// item's text.
struct ListItemRow<Marker: View>: View {
  @Environment(\.markdownConfig) private var config: MarkdownRenderConfig

  let children: [MarkdownRenderable]
  let spacing: CGFloat
  let accessibilityLabel: (String) -> String
  @ViewBuilder let marker: () -> Marker

  var body: some View {
    HStack(alignment: .centerOfFirstLine, spacing: spacing) {
      marker()
      VStack(alignment: .leading, spacing: 8) {
        if let firstChild = children.first {
          if case .paragraph(_, let contents) = firstChild {
            SingleBlockView(renderable: firstChild)
              .accessibilityLabel(Text(accessibilityLabel(contents.string)))
          } else {
            SingleBlockView(renderable: firstChild)
          }
        }
        if children.count > 1 {
          BlockView(renderables: Array(children.dropFirst()), spacing: 8)
        }
      }
      // Set the guide on the column. Nested rows define the same guide, and
      // SwiftUI would otherwise combine theirs with the first line's.
      .alignmentGuide(.centerOfFirstLine) { _ in firstLineCentre }
      Spacer(minLength: 0)
    }
  }

  private var firstLineCentre: CGFloat {
    switch children.first {
    case .paragraph(_, let contents), .heading(_, _, let contents):
      return contents.firstLineFont.lineHeight / 2
    default:
      return config.paragraphStyle.textFonts.normal.lineHeight / 2
    }
  }
}

struct ListCheckbox: View {
  let checkbox: MarkdownListItem.Checkbox

  var body: some View {
    Image(systemName: checkbox == .checked ? "checkmark.square.fill" : "square")
      .resizable()
      .frame(width: 12, height: 12)
      .foregroundStyle(Color.Theme.Foreground.Primary.Primary450)
      .transition(.opacity)
  }
}

private extension NSAttributedString {
  /// The font that sets the height of the first line. It prevents marker
  /// misalignment when the paragraph renders off-screen.
  var firstLineFont: MDFont {
    guard length > 0 else { return Typography.base.mdFont }
    if let citation = attribute(.attachment, at: 0, effectiveRange: nil) as? InlineCitationAttachment {
      return citation.font
    }
    var found: MDFont?
    enumerateAttribute(.font, in: NSRange(location: 0, length: length)) { value, _, stop in
      guard let font = value as? MDFont else { return }
      found = font
      stop.pointee = true
    }
    return found ?? Typography.base.mdFont
  }
}

func markdownListAccessibilityLabel(
  for item: String,
  at index: Int,
  length: Int,
  checkbox: MarkdownListItem.Checkbox? = nil
) -> String {
  let label = String.markdownListItem(length: length, index: index + 1, item: item)
  switch checkbox {
  case .checked: return "\(label), \(String.taskListItemChecked)"
  case .unchecked: return "\(label), \(String.taskListItemUnchecked)"
  case .none: return label
  }
}
