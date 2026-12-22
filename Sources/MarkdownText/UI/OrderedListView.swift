//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import SwiftUI

struct OrderedListView: View {

  let items: [MarkdownListItem]
  @Environment(\.markdownConfig) var config: MarkdownRenderConfig
  var startIndex: UInt = 1

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(0..<items.count, id: \.self) { idx in
        let item = items[idx]
        ListItemRow(
          children: item.children,
          spacing: 11,
          accessibilityLabel: {
            markdownListAccessibilityLabel(for: $0, at: idx, length: items.count, checkbox: item.checkbox)
          },
          marker: {
            HStack(spacing: 6) {
              // The widest number reserves the column, so text stays aligned
              // when a list passes 9 or 99.
              ZStack(alignment: .trailing) {
                number(at: items.count - 1).hidden()
                number(at: idx)
              }
              if let checkbox = item.checkbox {
                ListCheckbox(checkbox: checkbox)
              }
            }
          }
        )
      }
    }
  }

  private func number(at index: Int) -> some View {
    Text(verbatim: "\(startIndex + UInt(index)).")
      .font(config.orderedListStyle.textFonts, bold: true)
      .monospacedDigit()
      .foregroundStyle(config.orderedListStyle.textColor)
      .transition(.opacity)
  }
}

#Preview(body: {
  let items: [MarkdownListItem] = (0..<40).map { i in
    MarkdownListItem(children: [.paragraph(id: "\(i)", content: NSMutableAttributedString(string: "item \(i + 1)"))], startsWithBold: false)
  }
  return ScrollView {
    OrderedListView(items: items)
  }
})
