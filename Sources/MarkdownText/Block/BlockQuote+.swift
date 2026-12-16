//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import Markdown
import SwiftUI

extension BlockQuote: BlockConvertible {
  func convert(attributeContainer: NSAttributeContainer, config: MarkdownRenderConfig) -> MarkdownRenderable {
    let quoteConfig = config.withParagraphStyle(value: config.blockQuoteStyle)
    return .blockQuote(id: id, children: blockConvertibleChildren.map {
      $0.convert(attributeContainer: attributeContainer, config: quoteConfig)
    })
  }
}
