//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Markdown

/// Restores `~text~` to literal text. The parser accepts one or two tildes and
/// does not expose the option that requires two.
enum SingleTildeRewriter {

  static func rewrite(_ document: Document) -> Document {
    rewriteChildren(of: document) as? Document ?? document
  }

  private static func rewriteChildren(of markup: Markup) -> Markup {
    guard markup.childCount > 0 else { return markup }
    return markup.withUncheckedChildren(markup.children.flatMap { child -> [Markup] in
      let rewritten = rewriteChildren(of: child)
      guard child is Strikethrough, delimiterLength(of: child) == 1 else { return [rewritten] }
      return [Text("~")] + Array(rewritten.children) + [Text("~")]
    })
  }

  private static func delimiterLength(of markup: Markup) -> Int? {
    guard let start = markup.range?.lowerBound,
          let contentStart = markup.child(at: 0)?.range?.lowerBound,
          start.line == contentStart.line else { return nil }
    return contentStart.column - start.column
  }
}
