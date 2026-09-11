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
    var placeholderColor: Color = OL.Colors.placeholder

    var body: some View {
        GrowingTextView(
            text: $text,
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
    var isFocused: Bool
    var onFocusChange: (Bool) -> Void

    static let font = UIFont(name: OL.FontName.light, size: 20) ?? .systemFont(ofSize: 20, weight: .light)

    static var attributes: [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 6
        return [.font: font, .paragraphStyle: paragraph, .foregroundColor: UIColor.black]
    }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.typingAttributes = Self.attributes
        view.attributedText = NSAttributedString(string: text, attributes: Self.attributes)
        view.delegate = context.coordinator
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        if view.text != text {
            view.attributedText = NSAttributedString(string: text, attributes: Self.attributes)
        }
        view.typingAttributes = Self.attributes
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
        init(_ parent: GrowingTextView) { self.parent = parent }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
        }
        func textViewDidBeginEditing(_ textView: UITextView) { parent.onFocusChange(true) }
        func textViewDidEndEditing(_ textView: UITextView) { parent.onFocusChange(false) }
    }
}
