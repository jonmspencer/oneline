import SwiftUI

/// Top of Main (Figma 1:147, 2026-09-03): streak pill, "Today never happens again",
/// and the profile picture.
struct HomeHeader: View {
    let streak: Int
    /// How many days have an entry, ever. The streak pill shows it by turns with the streak.
    var logged = 0
    /// How many words have been written, ever. The streak pill shows it after the days logged.
    var words = 0
    let name: String
    /// Today has an entry, so the headline comes from `Greetings.headlinesAfterEntry`.
    var wroteToday = false
    /// The person's own photo, if they have added one.
    var photo: Data?
    /// Tapping the profile picture opens the profile.
    var onProfile: () -> Void = {}

    /// The headlines picked for this launch, before the name is filled in: one for a day
    /// still to be written, one for after.
    @State private var template = ""
    @State private var templateAfterEntry = ""
    /// Follows the name and today's entry as they are now, so either shows at once.
    private var headline: String {
        Greetings.headline(wroteToday && !templateAfterEntry.isEmpty ? templateAfterEntry : template, for: name)
    }
    /// Width of the header. On a wide screen (iPhone Duo open) the headline runs across
    /// the free space instead of stacking in three short lines.
    @State private var width: CGFloat = 0
    /// On a wide window (Mac, iPad) the headline is larger.
    @Environment(\.wide) private var wide

    var body: some View {
        HStack(alignment: .headline) {
            // The streak pill always sits 16pt above the headline, however many lines it runs to.
            VStack(alignment: .leading, spacing: 16) {
                StreakPill(days: streak, logged: logged, words: words)
                Text(width >= OL.Metrics.wideWidth ? headline.replacingOccurrences(of: "\n", with: " ") : headline)
                    .font(OL.display(wide != nil ? 44 : 32))
                    .lineSpacing(0)
                    .foregroundStyle(OL.Colors.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .alignmentGuide(.headline) { $0[VerticalAlignment.center] }
            }
            Spacer()
            Button(action: onProfile) {
                ProfilePicture(photo: photo)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profile")
        }
        .padding(.horizontal, OL.Metrics.homePadding)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onAppear {
            if template.isEmpty { template = Greetings.headlines.randomElement() ?? Greetings.headlines[0] }
            if templateAfterEntry.isEmpty { templateAfterEntry = Greetings.headlinesAfterEntry.randomElement() ?? "" }
        }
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

/// "223 Day Streak": flame + 14 Regular on the theme's streak capsule (Classic: white on
/// 10% white glass). On appear the badge fades in, then the count rolls up to the real streak.
/// Every ten seconds it turns between the streak, how many days are logged and how many words
/// are written, the words rolling over as the month label's do (`RollingText`).
struct StreakPill: View {
    let days: Int
    var logged = 0
    var words = 0

    @Environment(\.look) private var look
    @State private var shown = false
    @State private var displayed = 0
    /// Showing the days logged in place of the streak.
    @State private var showsLogged = false
    /// Showing the words written in place of the streak.
    @State private var showsWords = false

    private var label: String {
        if showsWords { return words == 1 ? "1 Word Written" : "\(Self.short(words)) Words Written" }
        if showsLogged { return logged == 1 ? "1 Day Logged" : "\(logged) Days Logged" }
        return displayed == 1 ? "1 Day Streak" : "\(displayed) Day Streak"
    }

    var body: some View {
        HStack(spacing: 6) {
            // The flame for the streak; a solid circle with a check for days logged; a solid circle with an "a" for words.
            Image(showsWords ? "icon-a-circle" : showsLogged ? "icon-check-circle" : "icon-flame")
                .resizable()
                .frame(width: 16, height: 16)
            RollingText(label, font: OL.text(14), color: look.backdrop.ink, duration: showsLogged || showsWords ? 0.35 : 0.18)
        }
        .foregroundStyle(look.backdrop.ink)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background { Plated(plate: look.streak, shape: Capsule()) }
        .opacity(shown ? 1 : 0)
        .onAppear {
            guard !shown else { return }
            withAnimation(.easeOut(duration: 0.45)) { shown = true }
            Task { await rollUp(to: days) }
        }
        .task {
            // Nothing to turn to until a day is logged.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(10))
                guard !Task.isCancelled else { return }
                // Streak, then days logged, then words written, then round again.
                let afterLogged = showsLogged
                showsLogged = logged > 0 && !showsLogged && !showsWords
                showsWords = words > 0 && afterLogged
            }
        }
        .onChange(of: days) { _, target in
            // A new line was written: roll from where we are to the new count.
            Task { await rollUp(to: target) }
        }
    }

    /// A count in three digits at most: 350, 3.5k, 350k, 25.3m. Cut short, never rounded up.
    static func short(_ count: Int) -> String {
        for (unit, suffix) in [(1_000_000, "m"), (1_000, "k")] where count >= unit {
            let tenths = count * 10 / unit
            if tenths >= 1000 || tenths % 10 == 0 { return "\(tenths / 10)\(suffix)" }
            return "\(tenths / 10).\(tenths % 10)\(suffix)"
        }
        return "\(count)"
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

/// 98pt rounded square, radius 32 (Figma "Profile Pic", 49:2781): the person's photo, or
/// the Empty variant, on Classic a black tile with a white user icon.
struct ProfilePicture: View {
    var photo: Data?

    @Environment(\.look) private var look
    /// On a wide window the empty tile is the glass of a date with an entry, so it never
    /// sits black on a dark background.
    @Environment(\.wide) private var wide

    var body: some View {
        if wide != nil, photo == nil {
            Image("icon-user")
                .resizable()
                .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
                .foregroundStyle(look.backdrop.ink)
                .frame(width: 98, height: 98)
                .background { Plated(plate: look.dateEntry, shape: RoundedRectangle(cornerRadius: 32, style: .continuous)) }
        } else {
            tile
        }
    }

    private var tile: some View {
        let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)
        return Group {
            if let photo, let image = UIImage(data: photo) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image("icon-user")
                    .resizable()
                    .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
                    .foregroundStyle(look.onTile)
            }
        }
        .frame(width: 98, height: 98)
        // The fill, then the clip, as the black tile has always been drawn. Glass adds a
        // blur behind it; an edge or a rim goes on top, and only on the empty tile.
        .background(look.tile.tint)
        .background {
            if look.tile.system != nil, photo == nil {
                SystemPane(plate: look.tile, shape: shape)
            } else if let blur = look.tile.blur {
                BackdropBlur(radius: blur)
            }
        }
        .clipShape(shape)
        .overlay {
            if photo == nil, let edge = look.tile.edge {
                shape.strokeBorder(edge, lineWidth: look.tile.edgeWidth)
            }
            if photo == nil, look.tile.rim {
                shape.strokeBorder(Plate.rimLight, lineWidth: 1)
            }
        }
    }
}
