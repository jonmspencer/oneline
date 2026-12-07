import SwiftUI
import UIKit

/// A growing text editor with no scrolling of its own: it sizes to its content so the
/// entry around it is the one and only scroll. Backed by a non-scrolling `UITextView`,
/// which reports its height honestly and draws every line. Focus is driven by `focus`.
struct LineEditor<Tag: Hashable>: View {
    @Binding var text: String
    let tag: Tag
    @Binding var focus: Tag?
    var placeholder: String = ""
    var placeholderColor = OL.Colors.placeholder
    /// Given, the tag or person being typed at the caret is reported here, and a pick
    /// from the suggestions lands back in the text.
    var mentions: MentionBridge?

    @Environment(\.surface) private var surface

    var body: some View {
        GrowingTextView(
            text: $text,
            ink: UIColor(surface.ink),
            isFocused: focus == tag,
            mentions: mentions,
            onFocusChange: { focused in
                if focused { focus = tag } else if focus == tag { focus = nil }
            }
        )
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .topLeading) {
            if text.isEmpty && !placeholder.isEmpty {
                Text(placeholder)
                    .font(OL.display(20))
                    .lineSpacing(6)
                    .foregroundStyle(placeholderColor)
                    .allowsHitTesting(false)
            }
        }
    }
}

private struct GrowingTextView: UIViewRepresentable {
    @Binding var text: String
    /// The colour of the writing: the surface's ink.
    var ink: UIColor
    var isFocused: Bool
    var mentions: MentionBridge?
    var onFocusChange: (Bool) -> Void

    static let font = UIFont(name: OL.FontName.light, size: 20) ?? .systemFont(ofSize: 20, weight: .light)

    fileprivate var attributes: [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 6
        return [.font: Self.font, .paragraphStyle: paragraph, .foregroundColor: ink]
    }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.typingAttributes = attributes
        view.attributedText = NSAttributedString(string: text, attributes: attributes)
        Mentions.mark(view.textStorage, base: attributes)
        view.delegate = context.coordinator
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        context.coordinator.ink = ink.cgColor
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        // Rewritten when the words differ, or when a change of theme has changed their colour.
        let recoloured = context.coordinator.ink != ink.cgColor
        context.coordinator.ink = ink.cgColor
        context.coordinator.parent = self
        if view.text != text || recoloured {
            view.attributedText = NSAttributedString(string: text, attributes: attributes)
            // Tags and people are underlined, here as everywhere they are shown.
            Mentions.mark(view.textStorage, base: attributes)
        }
        view.typingAttributes = attributes
        if isFocused && !view.isFirstResponder {
            DispatchQueue.main.async { view.becomeFirstResponder() }
        } else if !isFocused && view.isFirstResponder {
            DispatchQueue.main.async { view.resignFirstResponder() }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? UIScreen.main.bounds.width
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(size.height, Self.font.lineHeight))
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: GrowingTextView
        /// The colour the writing was last drawn in.
        var ink: CGColor?
        init(_ parent: GrowingTextView) { self.parent = parent }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
            // Never while a word is still being composed: restyling would end the composing.
            if textView.markedTextRange == nil {
                let caret = textView.selectedRange
                Mentions.mark(textView.textStorage, base: parent.attributes)
                textView.selectedRange = caret
                textView.typingAttributes = parent.attributes
            }
            report(textView)
        }
        func textViewDidBeginEditing(_ textView: UITextView) {
            parent.onFocusChange(true)
            report(textView)
        }
        func textViewDidEndEditing(_ textView: UITextView) {
            parent.onFocusChange(false)
            if let bridge = parent.mentions, bridge.owner == ObjectIdentifier(textView) {
                bridge.typing = nil
                bridge.replace = nil
                bridge.owner = nil
            }
        }
        func textViewDidChangeSelection(_ textView: UITextView) {
            if textView.isFirstResponder { report(textView) }
        }

        /// Says what is being typed at the caret, and how to swap it for a pick.
        private func report(_ textView: UITextView) {
            guard let bridge = parent.mentions else { return }
            let selection = textView.selectedRange
            let typing = selection.length == 0 ? Mentions.typing(in: textView.text, caret: selection.location) : nil
            bridge.owner = ObjectIdentifier(textView)
            bridge.replace = { [weak self, weak textView] replacement in
                guard let self, let textView, let now = bridge.typing,
                      let start = textView.position(from: textView.beginningOfDocument, offset: now.range.location),
                      let end = textView.position(from: start, offset: now.range.length),
                      let range = textView.textRange(from: start, to: end) else { return }
                textView.replace(range, withText: replacement)
                self.textViewDidChange(textView)
            }
            if bridge.typing != typing { bridge.typing = typing }
        }
    }
}
