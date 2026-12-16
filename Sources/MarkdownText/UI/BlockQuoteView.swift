//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import SwiftUI

struct BlockQuoteView: View {
  @Environment(\.markdownConfig) private var config
  let children: [MarkdownRenderable]

  var body: some View {
    if !children.isEmpty {
      HStack(alignment: .top, spacing: 8) {
        QuoteDivider()
          .frame(width: 3)
        BlockView(renderables: children, spacing: 12)
          .environment(\.markdownConfig, config.withParagraphStyle(value: config.blockQuoteStyle))
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.vertical, 4)
          .fixedSize(horizontal: false, vertical: true)
      }
      .fixedSize(horizontal: false, vertical: true)
    }
  }
}

struct QuoteDivider: View {
  var body: some View {
    RoundedRectangle(cornerRadius: 8.0, style: .continuous)
      .foregroundStyle(Color.Theme.Stroke.Muted.Muted300)
  }
}
