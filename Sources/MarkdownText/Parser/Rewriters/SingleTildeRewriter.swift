//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Markdown

/// Restores `~text~` to literal text. The parser accepts one or two tildes and
/// does not expose the option that requires two.
enum SingleTildeRewriter {

  static func rewrite(_ document: Document) -> Document {
    rewrite(document)?.first as? Document ?? document
  }

  private static func rewrite(_ markup: Markup) -> [Markup]? {
    var changed = false
    let children = markup.children.flatMap { child -> [Markup] in
      guard let replacement = rewrite(child) else { return [child] }
      changed = true
      return replacement
    }
    if markup is Strikethrough, delimiterLength(of: markup) == 1 {
      return [Text("~")] + children + [Text("~")]
    }
    guard changed else { return nil }
    // Replacing an attached node also rebuilds all of its ancestors.
    return [markup.detachedFromParent.withUncheckedChildren(children)]
  }

  private static func delimiterLength(of markup: Markup) -> Int? {
    guard let start = markup.range?.lowerBound,
          let contentStart = markup.child(at: 0)?.range?.lowerBound,
          start.line == contentStart.line else { return nil }
    return contentStart.column - start.column
  }
}
