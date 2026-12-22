//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

enum MarkdownClipboard {

  #if canImport(UIKit)
  static func write(_ text: String, to pasteboard: UIPasteboard = .general) -> Bool {
    pasteboard.string = text
    return true
  }
  #elseif canImport(AppKit)
  static func write(_ text: String, to pasteboard: NSPasteboard = .general) -> Bool {
    pasteboard.clearContents()
    return pasteboard.setString(text, forType: .string)
  }
  #endif
}
