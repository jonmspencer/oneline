import SwiftUI

/// Figma "Prompt Bottom Row": the Prompt Me pill, then (unless the keyboard is up)
/// a hairline and the date / time footer. Editing a past entry drops the pill.
struct PromptBottomRow: View {
    let date: Date
    var showsPrompt: Bool = true
    var showsDateTime: Bool = true
    var onPrompt: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if showsPrompt {
                HStack(spacing: 8) {
                    PillButton(title: "Prompt Me", icon: "icon-lightbulb", action: onPrompt)
                }
            }
            if showsDateTime {
                DateTimeFooter(date: date)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Date left, time right, 14 Regular. `hairline` draws the 1px rule above it;
/// `showsDate: false` keeps only the time, right-aligned (same-day addendum, Figma 37:1745).
struct DateTimeFooter: View {
    let date: Date
    var hairline: Bool = true
    var showsDate: Bool = true

    var body: some View {
        VStack(spacing: 0) {
            if hairline { Hairline() }
            HStack {
                if showsDate {
                    Text(OLDate.day.string(from: date))
                }
                Spacer()
                Text(OLDate.time.string(from: date))
            }
            .font(OL.text(14))
            .foregroundStyle(OL.Colors.ink)
            .padding(.top, 16)
        }
    }
}

/// Bottom row for a settled entry: time spent writing it, and how often it was reopened.
struct StatsFooter: View {
    let journaledSeconds: Double
    let viewCount: Int
    /// Figma 39:1801: within six hours of creation only the journaled time is shown.
    var showsViews: Bool = true

    private var journaled: String {
        let minutes = Int((journaledSeconds / 60).rounded())
        switch minutes {
        case 0: return "Journaled under a minute"
        case 1: return "Journaled 1 minute"
        default: return "Journaled \(minutes) minutes"
        }
    }

    private var viewed: String {
        switch viewCount {
        case 1: return "Viewed once"
        default: return "Viewed \(viewCount) times"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Hairline()
            HStack {
                Text(journaled)
                Spacer()
                if showsViews {
                    Text(viewed)
                }
            }
            .font(OL.text(14))
            .foregroundStyle(OL.Colors.ink)
            .padding(.top, 16)
        }
    }
}
