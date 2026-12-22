//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import SwiftUI
import UniformTypeIdentifiers

/// A table's visible text, for the clipboard and for export. It excludes link
/// destinations because a host can replace them with private preview URLs.
struct MarkdownTableContent: Equatable {
  let headers: [String]
  let rows: [[String]]
  let alignments: [MarkdownColumnAlignment]

  init(headers: [NSAttributedString], rows: [[NSAttributedString]], alignments: [MarkdownColumnAlignment]) {
    self.headers = headers.map(\.selectionText)
    self.rows = rows.map { $0.map(\.selectionText) }
    self.alignments = alignments
  }

  var markdown: String {
    let rules = headers.indices.map { index -> String in
      switch alignments.indices.contains(index) ? alignments[index] : .leading {
      case .leading: "---"
      case .center: ":-:"
      case .trailing: "--:"
      }
    }
    let cells = ([headers] + rows).map { row in
      row.map { $0.replacingOccurrences(of: "|", with: "\\|").replacingOccurrences(of: "\n", with: "<br>") }
    }
    let lines = [cells[0], rules] + cells.dropFirst()
    return lines.map { "| " + $0.joined(separator: " | ") + " |" }.joined(separator: "\n")
  }

  var csv: String {
    ([headers] + rows).map { row in
      row.map { cell in
        guard cell.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return cell }
        return "\"" + cell.replacingOccurrences(of: "\"", with: "\"\"") + "\""
      }.joined(separator: ",")
    }.joined(separator: "\r\n")
  }
}

struct MarkdownTableFile: FileDocument {
  static let readableContentTypes: [UTType] = [.commaSeparatedText]

  let csv: String

  init(csv: String) {
    self.csv = csv
  }

  init(configuration: ReadConfiguration) throws {
    csv = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
  }

  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: Data(csv.utf8))
  }
}
