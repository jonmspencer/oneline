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

    @Environment(\.surface) private var surface

    var body: some View {
        GrowingTextView(
            text: $text,
            ink: UIColor(surface.ink),
            isFocused: focus == tag,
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
    var onFocusChange: (Bool) -> Void

    static let font = UIFont(name: OL.FontName.light, size: 20) ?? .systemFont(ofSize: 20, weight: .light)

    private var attributes: [NSAttributedString.Key: Any] {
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
        view.delegate = context.coordinator
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        context.coordinator.ink = ink.cgColor
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        // Rewritten when the words differ, or when a change of theme has changed their colour.
        let recoloured = context.coordinator.ink != ink.cgColor
        context.coordinator.ink = ink.cgColor
        if view.text != text || recoloured {
            view.attributedText = NSAttributedString(string: text, attributes: attributes)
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
        }
        func textViewDidBeginEditing(_ textView: UITextView) { parent.onFocusChange(true) }
        func textViewDidEndEditing(_ textView: UITextView) { parent.onFocusChange(false) }
    }
}
