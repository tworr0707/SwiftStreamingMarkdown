//
//  Copyright (c) Microsoft Corporation. All rights reserved.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

/// Options that control how a `MarkdownParser` processes input text.
public struct MarkdownParseOption {
  /// Whether to speculative rewrite the markdown if it is considered as incomplete
  /// Such as a string ends with a partial table or partial emphasis
  public let speculativeRewrite: Bool

  /// Specify how to parse latex
  public let latexMatchingRules: [LatexMatching]

  /// Whether to enable experimental block-level handling of Markdown images.
  ///
  /// When enabled, the parser rewrites paragraphs that contain images so each
  /// image is isolated into its own block-level paragraph.
  ///
  /// - Important: Image support is **experimental** and incomplete. There is no
  ///   image renderer yet, so an isolated image paragraph currently renders as
  ///   empty; enabling this only changes the parsed document structure. The
  ///   behavior, API, and rendering output may change in future releases.
  ///   Defaults to `false`.
  public let imageSupport: Bool

  /// Whether to replace straight quotes, `--` and `...` with typographic
  /// punctuation. Turn this off when text can contain command-line flags or
  /// other literal punctuation. Defaults to `true`.
  public let smartPunctuation: Bool

  /// Whether `~text~` strikes text through, as `~~text~~` does. Turn this off
  /// when a single tilde means "about", as in `5~10`. Defaults to `true`.
  public let singleTildeStrikethrough: Bool

  /// Create a new parse option.
  /// - Parameters:
  ///   - speculativeRewrite: See `speculativeRewrite`.
  ///   - latexMatchingRules: See `latexMatchingRules`. Defaults to every supported rule.
  ///   - imageSupport: See `imageSupport`. Experimental; defaults to `false`.
  ///   - smartPunctuation: See `smartPunctuation`. Defaults to `true`.
  ///   - singleTildeStrikethrough: See `singleTildeStrikethrough`. Defaults to `true`.
  public init(
    speculativeRewrite: Bool,
    latexMatchingRules: [LatexMatching] = LatexMatching.allCases,
    imageSupport: Bool = false,
    smartPunctuation: Bool = true,
    singleTildeStrikethrough: Bool = true
  ) {
    self.speculativeRewrite = speculativeRewrite
    self.latexMatchingRules = latexMatchingRules
    self.imageSupport = imageSupport
    self.smartPunctuation = smartPunctuation
    self.singleTildeStrikethrough = singleTildeStrikethrough
  }

  /// The set of delimiter forms the LaTeX preprocessor will recognize. Omitting
  /// a case leaves text matching that delimiter as plain markdown.
  public enum LatexMatching: String, Hashable, CaseIterable {
    /// Inline LaTeX delimited by `\(` … `\)`.
    case inlineSlashBracket
    /// Conservative inline LaTeX delimited by single dollar signs.
    case inlineDollar
    /// Block LaTeX delimited by `$$` … `$$`.
    case blockDollar
    /// Block LaTeX delimited by `\[` … `\]`.
    case blockSlashBracket
  }
}
