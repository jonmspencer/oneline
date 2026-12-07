import SwiftUI

/// The window when it is wide enough for more than the phone's one column: a Mac window,
/// or an iPad. A sidebar holds the places at the left; Home keeps the entry in the middle
/// and, with room, a third column at the right. Under `oneColumn` there is no `Wide` at
/// all and the app is the iPhone's.
struct Wide: Equatable {
    let width: CGFloat

    /// From this width up the window is wide. Below it: one column and the nav circle.
    static let oneColumn: CGFloat = 720
    /// From this width up the sidebar shows its names and Home has its third column.
    static let full: CGFloat = 1100

    /// The entry never runs wider than this, nor a place's page.
    static let entryMax: CGFloat = 928
    /// Search, and a person's or a tag's page, read better narrower.
    static let narrowMax: CGFloat = 640
    /// The gap between the sidebar and the window's edge, and around the sidebar.
    static let gutter: CGFloat = 8

    init?(width: CGFloat) {
        guard width >= Self.oneColumn else { return nil }
        self.width = width
    }

    /// The sidebar is icons only.
    var iconsOnly: Bool { width < Self.full }
    var sidebarWidth: CGFloat { iconsOnly ? 76 : 232 }
    /// Where everything right of the sidebar starts.
    var leading: CGFloat { Self.gutter + sidebarWidth + Self.gutter }
    /// The margin at the window's right edge.
    var trailing: CGFloat { iconsOnly ? 16 : 40 }

    /// Home's third column, when there is room for one.
    var columnWidth: CGFloat? { iconsOnly ? nil : (width >= 1300 ? 300 : 276) }
    private static let columnGap: CGFloat = 24

    /// The room right of the sidebar.
    private var room: CGFloat { max(width - leading - trailing, 1) }

    /// Where Home's entry column sits, as padding from the window's two sides. `column`
    /// says whether the third column is showing beside it.
    func home(column: Bool) -> (leading: CGFloat, trailing: CGFloat) {
        let side = column ? (columnWidth.map { $0 + Self.columnGap } ?? 0) : 0
        let entry = min(Self.entryMax, room - side)
        let spare = max(room - entry - side, 0) / 2
        return (leading + spare, width - (leading + spare + entry))
    }

    /// Where the third column sits, from the window's left edge.
    var columnX: CGFloat {
        let sides = home(column: true)
        return width - sides.trailing + Self.columnGap
    }

    /// Where a place sits, as padding from the window's two sides: centred in the room
    /// right of the sidebar, and no wider than `limit` (nil: all the room).
    func place(limit: CGFloat?) -> (leading: CGFloat, trailing: CGFloat) {
        // A place brings its own 24pt margins, which sit outside the limit.
        let most = limit.map { $0 + 2 * OL.Metrics.homePadding } ?? room
        let wide = min(most, room)
        let spare = (room - wide) / 2
        return (leading + spare, trailing + spare)
    }
}

private struct WideKey: EnvironmentKey {
    static let defaultValue: Wide? = nil
}

private struct PlaceSidesKey: EnvironmentKey {
    static let defaultValue: EdgeInsets? = nil
}

private struct PlaceBackHiddenKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Set when the window is wide. Nil on an iPhone.
    var wide: Wide? {
        get { self[WideKey.self] }
        set { self[WideKey.self] = newValue }
    }

    /// Where a place's page sits on a wide window, as padding from the window's two sides.
    /// Whatever the place opens over itself (a photo, a menu) still has the whole window.
    var placeSides: EdgeInsets? {
        get { self[PlaceSidesKey.self] }
        set { self[PlaceSidesKey.self] = newValue }
    }

    /// A place reached from the sidebar needs no back button: the sidebar is always there.
    var placeBackHidden: Bool {
        get { self[PlaceBackHiddenKey.self] }
        set { self[PlaceBackHiddenKey.self] = newValue }
    }
}

extension OL {
    /// What this device is called in the app's own words: "On this Mac".
    static var deviceName: String {
        #if targetEnvironment(macCatalyst)
        return "Mac"
        #else
        return UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        #endif
    }

    /// Where the open folder copy is found: Finder on a Mac, Files elsewhere.
    static var filesName: String {
        #if targetEnvironment(macCatalyst)
        return "Finder"
        #else
        return "Files"
        #endif
    }
}

/// Brightens what the pointer is over, on a Mac or an iPad with a trackpad. Nothing on a phone.
struct HoverLift: ViewModifier {
    var shape: AnyShape = AnyShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    @State private var over = false

    func body(content: Content) -> some View {
        content
            .overlay { shape.fill(Color.white.opacity(over ? 0.10 : 0)).allowsHitTesting(false) }
            .onHover { over = $0 }
            .animation(.easeOut(duration: 0.12), value: over)
    }
}

extension View {
    func hoverLift<S: Shape>(_ shape: S) -> some View { modifier(HoverLift(shape: AnyShape(shape))) }
}

#if targetEnvironment(macCatalyst)
/// The Mac window: no title in its bar, and never smaller than the one-column layout needs.
/// It may go as large as the screen, and full screen; the sections inside keep their own
/// largest widths.
enum MacWindow {
    static let smallest = CGSize(width: 480, height: 720)

    @MainActor
    static func prepare() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.sizeRestrictions?.minimumSize = smallest
            scene.titlebar?.titleVisibility = .hidden
            scene.titlebar?.toolbar = nil
            scene.titlebar?.separatorStyle = .none
        }
    }
}
#endif

#if DEBUG
/// Test hook: `-layoutSize 900x600` lays the whole app out as if the window were that
/// size, in the window's top left corner, so any size can be looked at in a screenshot.
struct TestLayoutSize: ViewModifier {
    private static let size: CGSize? = {
        guard let value = Preferences.launchValue(after: "-layoutSize") else { return nil }
        let parts = value.split(separator: "x").compactMap { Double($0) }
        return parts.count == 2 ? CGSize(width: parts[0], height: parts[1]) : nil
    }()

    func body(content: Content) -> some View {
        if let size = Self.size {
            content
                .frame(width: size.width, height: size.height)
                .clipped()
                .border(Color.red, width: 1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Color(white: 0.3))
                .ignoresSafeArea()
        } else {
            content
        }
    }
}
#endif
