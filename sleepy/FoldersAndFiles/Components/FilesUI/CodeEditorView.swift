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
    func makeNSView(context: Context) -> NSScrollView {
        let storage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        storage.addLayoutManager(layoutManager)
        let container = NSTextContainer()
        container.widthTracksTextView = true
        layoutManager.addTextContainer(container)

        let textView = CodeTextView(frame: .zero, textContainer: container)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)

        let scrollView = NSScrollView()
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
//        scrollView.hasHorizontalScroller = true
        
        textView.string = text
        textView.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.delegate = context.coordinator
        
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
        
        textView.drawsBackground = false
        scrollView.drawsBackground = false
        scrollView.wantsLayer = true
//        scrollView.layer?.cornerRadius = 40
        scrollView.layer?.masksToBounds = true
        return scrollView
    }
    
    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        if textView.string != text {
            textView.string = text
        }
    }
    
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    
    final class Coordinator: NSObject, NSTextViewDelegate {
        let parent: CodeEditorView
        var ruler: NSRulerView?
        var boundsObserver: NSObjectProtocol?
        
        init(_ parent: CodeEditorView) { self.parent = parent }
        deinit { if let o = boundsObserver { NotificationCenter.default.removeObserver(o) } }
        
        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
            ruler?.needsDisplay = true
        }
        func textViewDidChangeSelection(_ notification: Notification) {
            (notification.object as? NSTextView)?.needsDisplay = true
        }
    }
}


final class LineNumberRulerView: NSRulerView {
    private weak var textView: NSTextView?
    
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
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular),
            .foregroundColor: NSColor.secondaryLabelColor,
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

    override func draw(_ dirtyRect: NSRect) {
        drawCurrentLine()
        super.draw(dirtyRect)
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
