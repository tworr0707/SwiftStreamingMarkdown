//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import SwiftUI

struct UnorderedListView: View {

  let items: [MarkdownListItem]
  let nestedLevel: Int

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(0..<items.count, id: \.self) { idx in
        let item = items[idx]
        ListItemRow(
          children: item.children,
          spacing: 1,
          accessibilityLabel: {
            markdownListAccessibilityLabel(for: $0, at: idx, length: items.count, checkbox: item.checkbox)
          },
          marker: { bulletView(forListItem: item) }
        )
      }
    }
  }

  func bulletView(forListItem listItem: MarkdownListItem) -> some View {
    ZStack(alignment: .trailing) {
      if let checkbox = listItem.checkbox {
        ListCheckbox(checkbox: checkbox)
      } else {
        Image(systemName: nestedLevel.isMultiple(of: 2) ? "circle.fill" : "circle")
          .resizable()
          .frame(width: 4, height: 4)
          .foregroundStyle(Color.Theme.Foreground.Primary.Primary450)
          .transition(.opacity)
      }
    }.frame(width: 22.0)
  }
}

extension VerticalAlignment {
  private enum CenterOfFirstLine: AlignmentID {
    static func defaultValue(in context: ViewDimensions) -> CGFloat {
      let heightAfterFirstLine = context[.lastTextBaseline] - context[.firstTextBaseline]
      let heightOfFirstLine = context.height - heightAfterFirstLine
      return heightOfFirstLine / 2
    }
  }
  static let centerOfFirstLine = Self(CenterOfFirstLine.self)
}

#Preview(body: {
  return UnorderedListView(items: [
    MarkdownListItem(children: [.paragraph(id: "1-1",
                                           content: NSMutableAttributedString(string: "item 1"))],
                     startsWithBold: false),
    MarkdownListItem(children: [.paragraph(id: "1-2",
                                           content: NSMutableAttributedString(string: "item 2"))],
                     startsWithBold: false),
    MarkdownListItem(children: [.paragraph(id: "1-3",
                                           content: NSMutableAttributedString(string: "item 3, this is a very long item with a lot of texts. it may create a multi-line paragraph."))],
                     startsWithBold: false),
    MarkdownListItem(children: [.paragraph(id: "1-4",
                                           content: NSMutableAttributedString(string: "a completed task"))],
                     startsWithBold: false,
                     checkbox: .checked),
    MarkdownListItem(children: [.paragraph(id: "1-5",
                                           content: NSMutableAttributedString(string: "an open task"))],
                     startsWithBold: false,
                     checkbox: .unchecked)
  ],
  nestedLevel: 0).padding()
})
