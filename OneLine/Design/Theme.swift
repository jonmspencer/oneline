import SwiftUI

/// Design tokens pulled from the Figma file (see .design/app-v1/DIRECTION.md).
enum OL {
    enum FontName {
        static let light = "PPNikkeiJournal-Light"
        static let regular = "PPNikkeiJournal-Regular"
    }

    /// Display voice: placeholder, greeting, prompt bubble, entry body while writing.
    static func display(_ size: CGFloat = 20) -> Font { .custom(FontName.light, size: size) }
    /// Everything else: pills (16), dates, times, header labels, list bodies (14).
    static func text(_ size: CGFloat) -> Font { .custom(FontName.regular, size: size) }

    /// The six stops of Jon's generated gradient (2026-09-02). They replace both the
    /// atmosphere image and the flat #005CFF accent.
    enum Palette {
        static let navy = Color(hex: 0x0F2F65)
        static let pink = Color(hex: 0xE687D8)
        static let blue = Color(hex: 0x347BD1)
        static let periwinkle = Color(hex: 0x6890E2)
        static let deep = Color(hex: 0x07265C)
        static let lavender = Color(hex: 0xA88BDF)
    }

    /// Colours that follow the theme and the surface they are drawn on (see `Look`). On
    /// Classic's white card and sheet they are the Figma values: black ink, white ground,
    /// a 10% hairline, a 40% placeholder.
    enum Colors {
        static let ink = Tone(role: .ink)
        static let ground = Tone(role: .ground)
        /// Solid fallback where a gradient can't be used.
        static let accent = Palette.blue
        static let hairline = Tone(role: .hairline)
        static let placeholder = Tone(role: .placeholder)
        /// The quietest ask: "Something more to add?".
        static let faint = Tone(role: .faint)
    }

    enum Gradients {
        /// The accent for controls and prompt text: Save circle, outlined buttons, bubble.
        static var accent: LinearGradient {
            LinearGradient(
                colors: [Palette.navy, Palette.blue, Palette.periwinkle, Palette.lavender],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
        /// Prompt text: the darker half of the run only, so every word stays legible on the wash.
        static var accentText: LinearGradient {
            LinearGradient(colors: [Palette.navy, Palette.blue, Palette.periwinkle], startPoint: .leading, endPoint: .trailing)
        }
        /// The same run, faint, for the prompt bubble fill.
        static var accentWash: LinearGradient {
            LinearGradient(
                colors: [Palette.blue.opacity(0.14), Palette.periwinkle.opacity(0.14), Palette.lavender.opacity(0.16)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
    }

    enum Metrics {
        static let surfaceRadius: CGFloat = 32
        static let pillRadius: CGFloat = 100
        static let iconSize: CGFloat = 24
        static let circleButton: CGFloat = 48
        static let sheetPadding: CGFloat = 16
        static let homePadding: CGFloat = 24
        static let cardPadding: CGFloat = 32
        /// From this width up the layout is wide (iPhone Duo open); no portrait iPhone reaches it.
        static let wideWidth: CGFloat = 600
    }
}

enum OLDate {
    /// "Sunday, August 30"
    static let day: DateFormatter = {
        let f = DateFormatter()
        f.locale = .autoupdatingCurrent
        f.setLocalizedDateFormatFromTemplate("EEEEMMMMd")
        return f
    }()

    /// "August 30"
    static let shortDay: DateFormatter = {
        let f = DateFormatter()
        f.locale = .autoupdatingCurrent
        f.setLocalizedDateFormatFromTemplate("MMMMd")
        return f
    }()

    /// "11:00pm"
    static let time: DateFormatter = {
        let f = DateFormatter()
        f.locale = .autoupdatingCurrent
        f.dateFormat = "h:mma"
        f.amSymbol = "am"
        f.pmSymbol = "pm"
        return f
    }()
}

struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(OL.Colors.hairline)
            .frame(height: 1)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
