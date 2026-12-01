import SwiftUI

/// Top of Main (Figma 1:147, 2026-09-03): streak pill, "Today never happens again",
/// and the profile picture.
struct HomeHeader: View {
    let streak: Int
    let name: String

    @State private var headline = ""
    /// Width of the header. On a wide screen (iPhone Duo open) the headline runs across
    /// the free space instead of stacking in three short lines.
    @State private var width: CGFloat = 0

    var body: some View {
        HStack(alignment: .headline) {
            // The streak pill always sits 16pt above the headline, however many lines it runs to.
            VStack(alignment: .leading, spacing: 16) {
                StreakPill(days: streak)
                Text(width >= OL.Metrics.wideWidth ? headline.replacingOccurrences(of: "\n", with: " ") : headline)
                    .font(OL.display(32))
                    .lineSpacing(0)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .alignmentGuide(.headline) { $0[VerticalAlignment.center] }
            }
            Spacer()
            ProfilePicture()
        }
        .padding(.horizontal, OL.Metrics.homePadding)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onAppear { if headline.isEmpty { headline = Greetings.randomHeadline(for: name) } }
    }
}

private extension VerticalAlignment {
    /// The headline's vertical centre. The profile picture centres on the headline itself,
    /// not on the headline plus the pill above it.
    enum Headline: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }
    static let headline = VerticalAlignment(Headline.self)
}

/// "223 Day Streak": flame + 14 Regular white on a 10% white glass capsule.
/// On appear the badge fades in, then the count rolls up to the real streak.
struct StreakPill: View {
    let days: Int

    @State private var shown = false
    @State private var displayed = 0

    var body: some View {
        HStack(spacing: 6) {
            Image("icon-flame")
                .resizable()
                .frame(width: 16, height: 16)
            RollingText(displayed == 1 ? "1 Day Streak" : "\(displayed) Day Streak", font: OL.text(14), color: .white, duration: 0.18)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.10), in: Capsule())
        .opacity(shown ? 1 : 0)
        .onAppear {
            guard !shown else { return }
            withAnimation(.easeOut(duration: 0.45)) { shown = true }
            Task { await rollUp(to: days) }
        }
        .onChange(of: days) { _, target in
            // A new line was written: roll from where we are to the new count.
            Task { await rollUp(to: target) }
        }
    }

    /// Counts from the current value to `target` in at most a dozen rolls over ~0.8s.
    @MainActor
    private func rollUp(to target: Int) async {
        try? await Task.sleep(for: .milliseconds(450))
        let start = displayed
        let distance = abs(target - start)
        guard distance > 0 else { return }
        let steps = min(distance, 12)
        for i in 1...steps {
            displayed = start + (target - start) * i / steps
            try? await Task.sleep(for: .milliseconds(800 / UInt64(steps)))
        }
        displayed = target
    }
}

/// 98pt rounded square, radius 32. A placeholder photo until profiles exist.
struct ProfilePicture: View {
    var body: some View {
        Image("avatar-placeholder")
            .resizable()
            .scaledToFill()
            .frame(width: 98, height: 98)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
    }
}
