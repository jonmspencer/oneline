import SwiftUI

// MARK: - Theme

/// The looks the app can wear, picked in Settings. Classic is the app as designed, and
/// what everyone starts with. The others restyle the same screens: nothing moves.
enum Theme: String, CaseIterable, Identifiable {
    case classic, glass, paper, night, timeOfDay

    /// Where the choice is kept. Empty, or a name no longer known, is Classic.
    static let key = "theme"

    init(stored: String) { self = Theme(rawValue: stored) ?? .classic }

    var id: String { rawValue }

    var name: String {
        switch self {
        case .classic: "Classic"
        case .glass: "iOS Glass"
        case .paper: "Paper"
        case .night: "Night"
        case .timeOfDay: "Time of Day"
        }
    }

    /// What sits behind everything.
    enum Ground: Equatable {
        /// The background picked in Settings: a video, the gradient, or the mix.
        case chosen
        case flat(Color)
        /// A sky that follows the hour.
        case sky
    }

    var ground: Ground {
        switch self {
        case .classic, .glass: .chosen
        case .paper: .flat(Color(hex: 0xF2EEE5))
        case .night: .flat(.black)
        case .timeOfDay: .sky
        }
    }

    /// Time of Day changes only what is behind: everything on it is Classic.
    var look: Look {
        switch self {
        case .classic, .timeOfDay: .classic
        case .glass: .glass
        case .paper: .paper
        case .night: .night
        }
    }
}

// MARK: - A theme's colours

/// How something is filled: a colour, optionally over a blur of whatever is behind it,
/// with an optional edge, and glass's bright rim.
struct Plate: Equatable {
    var tint = Color.clear
    /// The radius of the blur behind the tint, as Figma gives it. None: nothing is blurred.
    var blur: CGFloat?
    var edge: Color?
    var edgeWidth: CGFloat = 1
    var rim = false
    /// Apple's own glass in place of a blur: the system material, lit and refracting, with
    /// the tint laid into it. `dark` keeps it dark under light type, whatever is behind it.
    var system: SystemGlass?
    var dark = true

    enum SystemGlass: Equatable { case regular, clear }

    /// The light that catches a pane of glass along its top-left and bottom-right.
    static let rimLight = LinearGradient(
        stops: [
            .init(color: .white.opacity(0.8), location: 0),
            .init(color: .white.opacity(0.08), location: 0.36),
            .init(color: .white.opacity(0.04), location: 0.64),
            .init(color: .white.opacity(0.55), location: 1),
        ],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
}

/// The app's accent on one surface: the tick's circle, the outlined circles, a prompt.
enum Accent: Equatable {
    /// The blue-to-lavender run.
    case gradient
    case flat(Color)

    /// Fills and strokes.
    var fill: AnyShapeStyle {
        switch self {
        case .gradient: AnyShapeStyle(OL.Gradients.accent)
        case .flat(let color): AnyShapeStyle(color)
        }
    }

    /// A prompt's words.
    var text: AnyShapeStyle {
        switch self {
        case .gradient: AnyShapeStyle(OL.Gradients.accentText)
        case .flat(let color): AnyShapeStyle(color)
        }
    }

    /// The faint fill of a prompt's bubble.
    var wash: AnyShapeStyle {
        switch self {
        case .gradient: AnyShapeStyle(OL.Gradients.accentWash)
        case .flat(let color): AnyShapeStyle(color.opacity(0.12))
        }
    }
}

/// The colours of whatever sits on one surface: the background, a card, or a sheet.
/// As declared it is Classic's white card and sheet.
struct Surface: Equatable {
    /// How the surface itself is drawn. The background has none.
    var plate = Plate(tint: .white)
    /// Dark enough that what sits on it is light.
    var isDark = false
    var ink = Color.black
    var hairline = Color.black.opacity(0.10)
    var placeholder = Color.black.opacity(0.40)
    /// The quietest ask: "Something more to add?".
    var faint = Color.black.opacity(0.24)
    /// The dashed outline of an empty photo.
    var dash = Color(hex: 0x8C8C8C)
    /// The primary pill and the full-width capsule, and what is written on them.
    var solid = Plate(tint: .black)
    var onSolid = Color.white
    /// The quieter pill beside it. Its label is ink.
    var ghost = Plate(edge: Color(hex: 0xD9D9D9))
    var accent = Accent.gradient
    var onAccent = Color.white
    /// A switch: on, off, its knob, and the padlock in a locked one.
    var switchOn = Color.black
    var switchOff = Color(hex: 0x8C8C8C)
    var knob = Color.white
    var onKnob = Color.black
    /// Words that delete: Delete Data, Remove Photo.
    var destructive = Color(hex: 0xD70015)
    /// The filled circle (the tick), when it is not the accent: its fill and its icon.
    var filled: Color?
    var onFilled = Color.black
}

/// Every colour and fill of one theme. As declared it is Classic.
struct Look: Equatable {
    /// What sits straight on the background, on a card, and on a sheet.
    var backdrop = Surface(
        isDark: true, ink: .white, hairline: .white.opacity(0.2),
        placeholder: .white.opacity(0.4), faint: .white.opacity(0.24)
    )
    var card = Surface()
    var sheet = Surface()

    /// The streak pill. Figma 49:2769: 10% white over a 222 background blur.
    var streak = Plate(tint: .white.opacity(0.10), blur: 222)
    /// The profile picture's empty tile, and the icon in it.
    var tile = Plate(tint: .black)
    var onTile = Color.white
    /// A date (Figma 46:2373): selected, a day with an entry, and a day with none. Each
    /// sits on a 111 background blur.
    var dateSelected = Plate(tint: .white, edge: .white)
    var onDateSelected = Color.black
    var dateEntry = Plate(tint: .white.opacity(0.10), blur: 111, edge: .white.opacity(0.2), edgeWidth: 1.4)
    var dateEmpty = Plate(tint: .black.opacity(0.25), blur: 111)
    var onDateEmpty = Color.white.opacity(0.4)
    /// The photo count on a card's gallery. It sits on a photo, so its label is always white.
    var badge = Plate(tint: .black)
    /// A toast. Its label is always black.
    var toast = Plate(tint: .white)
    /// "All Entries" beside the month: an underlined link, or the words with a chevron.
    var linkChevron = false
}

extension Look {
    static let classic = Look()

    /// Panes of Apple's glass over the chosen background. Glass cannot see through other
    /// glass, so what sits on a pane (the pills on the card) is a plain tint with a rim.
    static let glass: Look = {
        let white = Color.white
        let pane = Plate(system: .regular)
        let quietPane = Plate(system: .clear)
        let onPane = Plate(tint: white.opacity(0.12), rim: true)
        var look = Look()
        look.backdrop = Surface(
            isDark: true, ink: white, hairline: white.opacity(0.25),
            placeholder: white.opacity(0.5), faint: white.opacity(0.3),
            solid: quietPane, onSolid: white, ghost: quietPane
        )
        look.card = Surface(
            plate: pane,
            isDark: true, ink: white, hairline: white.opacity(0.25),
            placeholder: white.opacity(0.55), faint: white.opacity(0.3), dash: white.opacity(0.5),
            solid: Plate(tint: white.opacity(0.94)), onSolid: .black, ghost: onPane
        )
        // Every sheet (the entry, Profile and its pages, the confirmations) is the same
        // glass as the card, with white on it.
        look.sheet = look.card
        look.sheet.switchOn = white
        look.sheet.switchOff = white.opacity(0.3)
        look.sheet.knob = .black
        look.sheet.onKnob = white
        look.sheet.destructive = Color(hex: 0xFF6B6B)
        look.sheet.filled = white
        look.streak = pane
        look.tile = pane
        look.linkChevron = true
        look.dateSelected = Plate(tint: white.opacity(0.94))
        look.dateEntry = pane
        look.dateEmpty = quietPane
        look.onDateEmpty = white.opacity(0.7)
        look.badge = Plate(tint: .black.opacity(0.35), blur: 24)
        return look
    }()

    /// Ink on paper: a warm page, white cards with a hair of an edge, no colour.
    static let paper: Look = {
        let ink = Color(hex: 0x151515)
        let page = Plate(tint: .white, edge: .black.opacity(0.10))
        var look = Look()
        look.backdrop = Surface(
            isDark: false, ink: ink, hairline: .black.opacity(0.14),
            solid: Plate(edge: .black.opacity(0.22)), onSolid: ink, ghost: Plate(edge: .black.opacity(0.22))
        )
        look.card = Surface(plate: page, ink: ink, solid: Plate(tint: ink))
        look.sheet = Surface(plate: page, ink: ink, solid: Plate(tint: ink), accent: .flat(ink), switchOn: ink, onKnob: ink)
        look.streak = Plate(edge: .black.opacity(0.22))
        look.tile = Plate(tint: ink)
        look.linkChevron = true
        look.dateSelected = Plate(tint: ink)
        look.onDateSelected = .white
        look.dateEntry = Plate(edge: .black.opacity(0.35), edgeWidth: 1.4)
        look.dateEmpty = Plate()
        look.onDateEmpty = .black.opacity(0.6)
        look.badge = Plate(tint: ink)
        look.toast = Plate(tint: .white, edge: .black.opacity(0.10))
        return look
    }()

    /// White on black, with outlines where Classic has fills.
    static let night: Look = {
        let white = Color.white
        let dark = Surface(
            plate: Plate(tint: .black, edge: white.opacity(0.18)),
            isDark: true, ink: white, hairline: white.opacity(0.16),
            placeholder: white.opacity(0.6), faint: white.opacity(0.35), dash: white.opacity(0.5),
            solid: Plate(tint: white), onSolid: .black, ghost: Plate(edge: white.opacity(0.3)),
            accent: .flat(white), onAccent: .black,
            switchOn: white, switchOff: white.opacity(0.3), knob: .black, onKnob: white,
            destructive: Color(hex: 0xFF6B6B)
        )
        var look = Look()
        look.backdrop = dark
        look.backdrop.solid = Plate(edge: white.opacity(0.3))
        look.backdrop.onSolid = white
        look.card = dark
        look.sheet = dark
        look.streak = Plate(edge: white.opacity(0.24))
        look.linkChevron = true
        look.tile = Plate(tint: .black, edge: white.opacity(0.24))
        look.dateEntry = Plate(edge: white.opacity(0.3), edgeWidth: 1.4)
        look.dateEmpty = Plate()
        look.onDateEmpty = white.opacity(0.6)
        return look
    }()
}

// MARK: - Reaching the theme from a view

private struct LookKey: EnvironmentKey {
    static let defaultValue = Look.classic
}

private struct SurfaceKey: EnvironmentKey {
    static let defaultValue = Surface()
}

extension EnvironmentValues {
    /// The theme in use.
    var look: Look {
        get { self[LookKey.self] }
        set { self[LookKey.self] = newValue }
    }

    /// The surface a view is drawn on: the background, a card, or a sheet.
    var surface: Surface {
        get { self[SurfaceKey.self] }
        set { self[SurfaceKey.self] = newValue }
    }
}

extension View {
    /// Everything inside sits on this surface and takes its colours from it.
    func onSurface(_ surface: Surface) -> some View { environment(\.surface, surface) }
}

extension OL {
    /// A colour that follows the theme and the surface it is drawn on. `OL.Colors.ink` is
    /// black on Classic's white card and white on Night's black one.
    struct Tone: ShapeStyle {
        enum Role { case ink, ground, hairline, placeholder, faint, dash, destructive }

        let role: Role

        func resolve(in environment: EnvironmentValues) -> Color {
            let surface = environment.surface
            return switch role {
            case .ink: surface.ink
            case .ground: surface.plate.tint
            case .hairline: surface.hairline
            case .placeholder: surface.placeholder
            case .faint: surface.faint
            case .dash: surface.dash
            case .destructive: surface.destructive
            }
        }
    }
}

extension View {
    /// Draws a plate behind the view, in a shape. The tint is the view's own background,
    /// on its exact frame, as `background(_:in:)` draws it: a card or a capsule filled this
    /// way lands on the same pixels as one filled with a plain colour.
    func plated<S: InsettableShape>(_ plate: Plate, in shape: S) -> some View {
        modifier(PlateBackground(plate: plate, shape: shape))
    }
}

private struct PlateBackground<S: InsettableShape>: ViewModifier {
    let plate: Plate
    let shape: S

    func body(content: Content) -> some View {
        content
            .background {
                if let edge = plate.edge {
                    shape.strokeBorder(edge, lineWidth: plate.edgeWidth)
                }
                if plate.rim {
                    shape.strokeBorder(Plate.rimLight, lineWidth: 1)
                }
            }
            .background(plate.system == nil ? plate.tint : .clear, in: shape)
            .background {
                if plate.system != nil {
                    SystemPane(plate: plate, shape: shape)
                } else if let blur = plate.blur {
                    BackdropBlur(radius: blur)
                        .clipShape(shape)
                }
            }
    }
}

/// A pane of the system's glass in a shape, carrying the plate's tint.
struct SystemPane<S: Shape>: View {
    let plate: Plate
    let shape: S

    var body: some View {
        let glass: SwiftUI.Glass = plate.system == .clear ? .clear : .regular
        Color.clear
            .glassEffect(plate.tint == .clear ? glass : glass.tint(plate.tint), in: shape)
            .environment(\.colorScheme, plate.dark ? .dark : .light)
    }
}

/// A plate as a view of its own, for a background that picks between several: the fill of
/// a pill, a sheet, a date.
struct Plated<S: InsettableShape>: View {
    let plate: Plate
    let shape: S

    var body: some View {
        ZStack {
            if plate.system != nil {
                SystemPane(plate: plate, shape: shape)
            } else if let blur = plate.blur {
                Glass(tint: plate.tint, blur: blur, shape: shape)
            } else {
                shape.fill(plate.tint)
            }
            if let edge = plate.edge {
                shape.strokeBorder(edge, lineWidth: plate.edgeWidth)
            }
            if plate.rim {
                shape.strokeBorder(Plate.rimLight, lineWidth: 1)
            }
        }
    }
}
