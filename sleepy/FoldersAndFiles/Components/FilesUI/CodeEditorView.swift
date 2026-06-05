//
//  CodeEditor.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 30/5/26.
//

import SwiftUI
import AppKit


struct CodeEditorView: NSViewRepresentable {
    @Binding var text: String
    var language: Language
    var theme: Theme
    var font: NSFont
    var softWrap: Bool
    var diagnostics: [LSPDiagnostic] = []
    var diagnosticsToken: Int = 0
    var revealLine: Int? = nil
    var revealToken: Int = 0
    var goToDefinition: ((Int, Int) -> Void)? = nil

    func makeNSView(context: Context) -> NSScrollView {
        let storage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        storage.addLayoutManager(layoutManager)
        let container = NSTextContainer()
        layoutManager.addTextContainer(container)

        let textView = CodeTextView(frame: .zero, textContainer: container)
        textView.isVerticallyResizable = true
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)

        let scrollView = NSScrollView()
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true

        textView.string = text
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.usesFindBar = true // ⌘F find & replace (AppKit's find bar).
        textView.isIncrementalSearchingEnabled = true
        textView.delegate = context.coordinator
        textView.onCommandClick = { [weak textView] charIndex in
            guard let textView else { return }
            let ns = textView.string as NSString
            let position = Coordinator.position(for: charIndex, in: ns)
            context.coordinator.parent.goToDefinition?(position.line, position.character)
        }

        let ruler = LineNumberRulerView(scrollView: scrollView, textView: textView)
        scrollView.rulersVisible = true
        scrollView.hasVerticalRuler = true
        scrollView.verticalRulerView = ruler
        context.coordinator.ruler = ruler

        scrollView.contentView.postsBoundsChangedNotifications = true
        context.coordinator.boundsObserver = NotificationCenter.default.addObserver(
            forName: NSView.boundsDidChangeNotification,
            object: scrollView.contentView, queue: .main
        ) { [weak ruler] _ in ruler?.needsDisplay = true }

        scrollView.wantsLayer = true
        scrollView.layer?.cornerRadius = 20
        scrollView.layer?.masksToBounds = true

        context.coordinator.configure(textView: textView, scrollView: scrollView, language: language, theme: theme, font: font, softWrap: softWrap)
        context.coordinator.diagnostics = diagnostics
        context.coordinator.diagnosticsToken = diagnosticsToken
        context.coordinator.applyHighlight(to: textView)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? CodeTextView else { return }
        let coordinator = context.coordinator
        coordinator.parent = self // keep closures (goToDefinition) pointing at the latest state.

        if textView.string != text {
            textView.string = text
            coordinator.applyHighlight(to: textView)
        }
        // React to theme / font / language / wrap changes coming from Settings.
        if coordinator.needsReconfigure(language: language, theme: theme, font: font, softWrap: softWrap) {
            coordinator.configure(textView: textView, scrollView: scrollView, language: language, theme: theme, font: font, softWrap: softWrap)
            coordinator.applyHighlight(to: textView)
        }
        // New diagnostics from the language server.
        if coordinator.diagnosticsToken != diagnosticsToken {
            coordinator.diagnosticsToken = diagnosticsToken
            coordinator.diagnostics = diagnostics
            coordinator.applyHighlight(to: textView)
        }
        // A search hit / diagnostic asked to jump to a line.
        if revealToken != 0, coordinator.revealToken != revealToken {
            coordinator.revealToken = revealToken
            if let line = revealLine { coordinator.reveal(line: line, in: textView) }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CodeEditorView
        var ruler: LineNumberRulerView?
        var boundsObserver: NSObjectProtocol?

        private let highlighter: SyntaxHighlighting = TreeSitterHighlighter()
        private var highlightWork: DispatchWorkItem?

        private var language: Language = .plaintext
        private var theme: Theme = .midnight
        private var font: NSFont = .monospacedSystemFont(ofSize: 13, weight: .regular)
        private var softWrap = false
        var diagnostics: [LSPDiagnostic] = []
        var diagnosticsToken = -1
        var revealToken = 0

        init(_ parent: CodeEditorView) { self.parent = parent }
        deinit { if let o = boundsObserver { NotificationCenter.default.removeObserver(o) } }

        func needsReconfigure(language: Language, theme: Theme, font: NSFont, softWrap: Bool) -> Bool {
            self.language != language || self.theme.id != theme.id || self.font != font || self.softWrap != softWrap
        }

        // Apply the theme/font/wrap to the AppKit views and cache them for change detection.
        func configure(textView: CodeTextView, scrollView: NSScrollView, language: Language, theme: Theme, font: NSFont, softWrap: Bool) {
            self.language = language
            self.theme = theme
            self.font = font
            self.softWrap = softWrap

            textView.font = font
            textView.backgroundColor = theme.backgroundColor
            textView.drawsBackground = true
            textView.insertionPointColor = theme.foregroundColor
            textView.selectedTextAttributes = [.backgroundColor: theme.selectionColor]
            textView.typingAttributes = [.font: font, .foregroundColor: theme.foregroundColor]
            textView.currentLineColor = theme.currentLineColor

            scrollView.drawsBackground = true
            scrollView.backgroundColor = theme.backgroundColor

            ruler?.labelColor = theme.gutterColor
            ruler?.font = NSFont.monospacedDigitSystemFont(ofSize: max(10, font.pointSize - 2), weight: .regular)
            ruler?.needsDisplay = true

            configureWrap(textView: textView, scrollView: scrollView, softWrap: softWrap)
        }

        private func configureWrap(textView: CodeTextView, scrollView: NSScrollView, softWrap: Bool) {
            guard let container = textView.textContainer else { return }
            if softWrap {
                container.widthTracksTextView = true
                container.size = NSSize(width: scrollView.contentSize.width, height: CGFloat.greatestFiniteMagnitude)
                textView.isHorizontallyResizable = false
                textView.autoresizingMask = [.width]
                scrollView.hasHorizontalScroller = false
            }else {
                container.widthTracksTextView = false
                container.size = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
                textView.isHorizontallyResizable = true
                textView.autoresizingMask = []
                scrollView.hasHorizontalScroller = true
            }
        }

        // Repaint colours: reset to the theme default, layer token colours, then underline any
        // diagnostics from the language server.
        func applyHighlight(to textView: NSTextView) {
            guard let storage = textView.textStorage else { return }
            let ns = storage.string as NSString
            let full = NSRange(location: 0, length: storage.length)
            storage.beginEditing()
            storage.setAttributes([.font: font, .foregroundColor: theme.foregroundColor], range: full)
            for token in highlighter.tokens(for: storage.string, language: language) {
                let end = token.range.location + token.range.length
                guard token.range.location >= 0, end <= storage.length else { continue }
                storage.addAttribute(.foregroundColor, value: theme.nsColor(for: token.type), range: token.range)
            }
            applyDiagnostics(to: storage, ns: ns)
            storage.endEditing()

            // Feed the diagnostics to the views that render them on the line itself: inline messages
            // (drawn by the text view) and dots in the line-number gutter.
            (textView as? CodeTextView)?.diagnostics = diagnostics
            updateRulerDiagnostics()
        }

        // Tell the ruler which lines (1-based) carry an error / warning so it can mark them.
        private func updateRulerDiagnostics() {
            var errors = Set<Int>()
            var warnings = Set<Int>()
            for diagnostic in diagnostics {
                let line = diagnostic.line + 1
                if diagnostic.severity == .error { errors.insert(line) } else { warnings.insert(line) }
            }
            ruler?.errorLines = errors
            ruler?.warningLines = warnings
            ruler?.needsDisplay = true
        }

        private func applyDiagnostics(to storage: NSTextStorage, ns: NSString) {
            guard !diagnostics.isEmpty else { return }
            let lineStarts = lineStartOffsets(in: ns)
            for diagnostic in diagnostics {
                guard let start = offset(line: diagnostic.line, character: diagnostic.character, ns: ns, lineStarts: lineStarts),
                      let end = offset(line: diagnostic.endLine, character: diagnostic.endCharacter, ns: ns, lineStarts: lineStarts),
                      end > start, end <= ns.length else { continue }
                let range = NSRange(location: start, length: end - start)
                storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.thick.rawValue | NSUnderlineStyle.patternDot.rawValue, range: range)
                storage.addAttribute(.underlineColor, value: NSColor(diagnostic.severity.color), range: range)
            }
        }

        private func lineStartOffsets(in ns: NSString) -> [Int] {
            var starts = [0]
            for i in 0..<ns.length where ns.character(at: i) == 10 { starts.append(i + 1) }
            return starts
        }

        private func offset(line: Int, character: Int, ns: NSString, lineStarts: [Int]) -> Int? {
            guard line >= 0, line < lineStarts.count else { return nil }
            return min(lineStarts[line] + character, ns.length)
        }

        private func scheduleHighlight(for textView: NSTextView) {
            highlightWork?.cancel()
            let work = DispatchWorkItem { [weak self, weak textView] in
                guard let self, let textView else { return }
                self.applyHighlight(to: textView)
            }
            highlightWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
            ruler?.needsDisplay = true
            scheduleHighlight(for: textView)
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            (notification.object as? NSTextView)?.needsDisplay = true
        }

        // Scroll to a 1-based line, select it, and flash the find indicator. Deferred to the next
        // runloop so it also works the moment a freshly-opened file mounts (layout must exist).
        func reveal(line: Int, in textView: NSTextView) {
            DispatchQueue.main.async { [weak textView] in
                guard let textView else { return }
                let ns = textView.string as NSString
                guard ns.length > 0 else { return }
                let range = Self.range(ofLine: line, in: ns)
                textView.scrollRangeToVisible(range)
                textView.setSelectedRange(range)
                textView.showFindIndicator(for: range)
            }
        }

        // Convert a character offset to an LSP position (0-based line + UTF-16 character). NSString
        // is UTF-16, which is exactly what LSP positions count, so no extra conversion is needed.
        static func position(for offset: Int, in ns: NSString) -> (line: Int, character: Int) {
            let bound = min(max(offset, 0), ns.length)
            var line = 0, lineStart = 0, i = 0
            while i < bound {
                if ns.character(at: i) == 10 { line += 1; lineStart = i + 1 }
                i += 1
            }
            return (line, bound - lineStart)
        }

        // The character range of the 1-based `line`, trimmed of its trailing newline.
        private static func range(ofLine line: Int, in ns: NSString) -> NSRange {
            var index = 0
            var number = 1
            while number < line, index < ns.length {
                index = NSMaxRange(ns.lineRange(for: NSRange(location: index, length: 0)))
                number += 1
            }
            let full = ns.lineRange(for: NSRange(location: min(index, ns.length), length: 0))
            var length = full.length
            while length > 0 {
                let c = ns.character(at: full.location + length - 1)
                if c == 10 || c == 13 { length -= 1 }else { break }
            }
            return NSRange(location: full.location, length: length)
        }
    }
}


final class LineNumberRulerView: NSRulerView {
    private weak var textView: NSTextView?
    var labelColor: NSColor = .secondaryLabelColor
    var font: NSFont = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
    // 1-based line numbers that carry a diagnostic, marked with a dot in the gutter.
    var errorLines: Set<Int> = []
    var warningLines: Set<Int> = []

    init(scrollView: NSScrollView, textView: NSTextView) {
        self.textView = textView
        super.init(scrollView: scrollView, orientation: .verticalRuler)
        clientView = textView
        ruleThickness = 44
    }

    required init(coder: NSCoder) {
        fatalError("Not Used.")
    }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let textView,
              let layoutManager = textView.layoutManager,
              let textContainer = textView.textContainer else { return }

        let text = textView.string as NSString
        let insetY = textView.textContainerInset.height
        let yOffset = convert(NSPoint.zero, from: textView).y

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: labelColor,
        ]

        let visibleGlyphs = layoutManager.glyphRange(forBoundingRect: textView.visibleRect,
                                                     in: textContainer)
        let visibleChars = layoutManager.characterRange(forGlyphRange: visibleGlyphs,
                                                        actualGlyphRange: nil)

        var lineNumber = 1 + countNewlines(in: text, upTo: visibleChars.location)

        text.enumerateSubstrings(in: visibleChars,
                                 options: [.byLines, .substringNotRequired]) { _, lineRange, _, _ in
            let glyphRange = layoutManager.glyphRange(forCharacterRange: lineRange,
                                                      actualCharacterRange: nil)
            let lineRect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)

            let label = "\(lineNumber)" as NSString
            let size = label.size(withAttributes: attrs)
            let x = self.ruleThickness - size.width - 6
            let y = lineRect.minY + insetY + yOffset
            label.draw(at: NSPoint(x: x, y: y), withAttributes: attrs)

            if self.errorLines.contains(lineNumber) || self.warningLines.contains(lineNumber) {
                let markColor: NSColor = self.errorLines.contains(lineNumber) ? .systemRed : .systemOrange
                let diameter: CGFloat = 7
                let mark = NSBezierPath(ovalIn: NSRect(x: 3, y: y + (size.height - diameter) / 2, width: diameter, height: diameter))
                markColor.setFill()
                mark.fill()
            }

            lineNumber += 1
        }
    }

    private func countNewlines(in text: NSString, upTo index: Int) -> Int {
        var count = 0, i = 0
        while i < index { if text.character(at: i) == 10 { count += 1 }; i += 1 }
        return count
    }
}


final class CodeTextView: NSTextView {
    var currentLineColor = NSColor.white.withAlphaComponent(0.06)
    var onCommandClick: ((Int) -> Void)?
    // Diagnostics for the open file; their messages are drawn at the trailing end of each line.
    var diagnostics: [LSPDiagnostic] = [] {
        didSet { needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        drawCurrentLine()
        super.draw(dirtyRect)
        drawDiagnosticMessages()
    }

    // Draw each line's most-severe diagnostic message just past the end of the code, Xcode-style, so
    // the error is visible on the line itself (not only as an underline / in the Problems panel).
    private func drawDiagnosticMessages() {
        guard !diagnostics.isEmpty, let layoutManager, let textContainer else { return }
        let ns = string as NSString

        var lineStarts: [Int] = [0]
        for i in 0..<ns.length where ns.character(at: i) == 10 { lineStarts.append(i + 1) }

        // Keep the most severe diagnostic per line (lower rawValue == more severe).
        var perLine: [Int: LSPDiagnostic] = [:]
        for diagnostic in diagnostics {
            if let existing = perLine[diagnostic.line], existing.severity.rawValue <= diagnostic.severity.rawValue { continue }
            perLine[diagnostic.line] = diagnostic
        }

        let inset = textContainerInset
        for (line, diagnostic) in perLine {
            guard line >= 0, line < lineStarts.count else { continue }
            let lineRange = ns.lineRange(for: NSRange(location: lineStarts[line], length: 0))
            let glyphRange = layoutManager.glyphRange(forCharacterRange: lineRange, actualCharacterRange: nil)
            var rect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
            rect.origin.x += inset.width
            rect.origin.y += inset.height

            let message = diagnostic.message.replacingOccurrences(of: "\n", with: " ")
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: max(10, font?.pointSize ?? 12) - 1, weight: .medium),
                .foregroundColor: NSColor(diagnostic.severity.color).withAlphaComponent(0.85),
            ]
            let text = "  \(message)" as NSString
            let size = text.size(withAttributes: attributes)
            let y = rect.minY + (rect.height - size.height) / 2
            text.draw(at: NSPoint(x: rect.maxX + 10, y: y), withAttributes: attributes)
        }
    }

    // ⌘-click jumps to definition; a plain click falls through to normal selection.
    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            let point = convert(event.locationInWindow, from: nil)
            onCommandClick?(characterIndexForInsertion(at: point))
            return
        }
        super.mouseDown(with: event)
    }

    private func drawCurrentLine() {
        guard let layoutManager, let textContainer, selectedRanges.count == 1 else { return }
        let nsText = string as NSString
        let caret = min(selectedRange().location, nsText.length)
        let lineRange = nsText.lineRange(for: NSRange(location: caret, length: 0))
        let glyphRange = layoutManager.glyphRange(forCharacterRange: lineRange, actualCharacterRange: nil)

        var rect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
        rect.origin.x = 0
        rect.origin.y += textContainerInset.height
        rect.size.width = bounds.width

        currentLineColor.setFill()
        rect.fill()
    }
}
