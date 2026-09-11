import SwiftUI

/// Text whose changes roll like a counter: characters that stay put hold still while the
/// ones that change slide in and out (SwiftUI's numeric content transition). First used
/// for the month label above the dates row; reuse it anywhere a value ticks over.
///
///     RollingText("September 2026", font: OL.text(14), color: .white)
///
struct RollingText: View {
    let text: String
    var font: Font = OL.text(14)
    var color: Color = .white
    var duration: Double = 0.2

    init(_ text: String, font: Font = OL.text(14), color: Color = .white, duration: Double = 0.2) {
        self.text = text
        self.font = font
        self.color = color
        self.duration = duration
    }

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .contentTransition(.numericText())
            .animation(.easeOut(duration: duration), value: text)
    }
}

#Preview {
    struct Demo: View {
        @State private var month = "September 2026"
        var body: some View {
            VStack(spacing: 24) {
                RollingText(month, font: OL.text(24), color: .black)
                Button("Roll") {
                    month = month == "September 2026" ? "August 2026" : "September 2026"
                }
            }
            .padding()
        }
    }
    return Demo()
}
