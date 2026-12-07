import PhotosUI
import SwiftUI
import SwiftData

/// A photo and the day it belongs to, for the photo sheet.
struct PhotoRef {
    let day: Day
    let photo: DayPhoto
}

struct MainView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(ToastCenter.self) private var toasts
    @Query(sort: \Day.date, order: .reverse) private var days: [Day]

    /// The person's name and photo now come from their profile, set on first launch.
    @Query(sort: \Profile.updatedAt, order: .reverse) private var profiles: [Profile]
    /// The newest name that is not blank. A second device may add a profile of its own
    /// before iCloud has brought the first one down; a blank newer one never hides the name.
    private var displayName: String { profiles.lazy.map(\.trimmedName).first { !$0.isEmpty } ?? "" }
    /// The newest picture there is, for the same reason.
    private var displayPhoto: Data? { profiles.lazy.compactMap(\.photo).first }
    /// The profile being shown in its sheet, opened from the profile picture.
    @State private var openProfile: Profile?
    @State private var profileUp = false
    /// The photo being shown in its sheet.
    @State private var viewing: PhotoRef?
    @State private var photoUp = false
    /// The places the nav moves between. Each but Home sits straight on Home's background.
    enum Place: String { case home, entries, gallery, search, stats }

    /// `-openAll` and `-openPlace gallery` are screenshot hooks.
    @State private var place: Place = ProcessInfo.processInfo.arguments.contains("-openAll")
        ? .entries : (Preferences.launchValue(after: "-openPlace").flatMap(Place.init(rawValue:)) ?? .home)
    /// The nav at the foot, open as a bar or closed to its circle. `-openNav` is a screenshot hook.
    @State private var navOpen = ProcessInfo.processInfo.arguments.contains("-openNav")
    /// The gallery has a photo or its own menu open, so the nav steps aside.
    @State private var galleryBusy = false
    /// The person or tag whose entries are listed, over whatever place is showing.
    @State private var topic: Topic?
    /// Something other than Home is showing on the background.
    private var allUp: Bool { place != .home || topic != nil }

    // MARK: Wide windows (Mac, iPad)

    /// The window's width. Wide enough, the sidebar replaces the nav circle (see `Wide`).
    @State private var windowWidth: CGFloat = 0
    private var wide: Wide? { Wide(width: windowWidth) }
    /// The page Profile opens on, when it was opened from the sidebar's Your Data or Appearance.
    @State private var profileStart: ProfileView.Page?
    /// Home's third column shows once there is something to count.
    private var showsColumn: Bool { wide?.columnWidth != nil && days.contains { !$0.isEmpty } }
    private var homeSides: (leading: CGFloat, trailing: CGFloat) { wide?.home(column: showsColumn) ?? (0, 0) }
    /// How wide each place may run on a wide window: the gallery takes all the room.
    private var placeLimit: CGFloat? {
        if topic != nil { return Wide.narrowMax }
        switch place {
        case .gallery: return nil
        case .search: return Wide.narrowMax
        default: return Wide.entryMax
        }
    }
    private var placeSides: EdgeInsets? {
        wide.map { let s = $0.place(limit: placeLimit); return EdgeInsets(top: 24, leading: s.leading, bottom: 0, trailing: s.trailing) }
    }
    /// The photos across Home's card are taller on a wide window, where there is the room.
    private static let wideCardPhoto: CGFloat = 240
    /// The photos' height when there is room for all of it.
    private var fullCardPhoto: CGFloat { wide != nil ? Self.wideCardPhoto : FeaturedPhoto.height }
    /// Opens an entry from a list. On a wide window that is Home on that day, where the
    /// entry is written in place; on a phone it is the entry, over the list.
    private func open(_ day: Day) {
        if wide != nil { show(day) } else { openExisting(day) }
    }

    private static let places = [
        FloatingItem(id: Place.home, title: "Home", icon: "icon-home"),
        FloatingItem(id: Place.entries, title: "Entries", icon: "icon-list"),
        FloatingItem(id: Place.gallery, title: "Gallery", icon: "icon-image"),
        FloatingItem(id: Place.search, title: "Search", icon: "icon-search"),
        FloatingItem(id: Place.stats, title: "Stats", icon: "icon-bars"),
    ]
    /// How far the foot of Home's card stays from the foot of the screen, clear of the nav.
    private static let navClearance: CGFloat = navInset + navSize + 12
    /// The nav's circle is larger than the app's other circles, and sits a little outside
    /// the 24pt margins everything else keeps, in the corner, so it never lands on a control.
    private static let navSize: CGFloat = 64
    private static let navInset: CGFloat = 16
    /// How tall the photos across the top of Home's card are: full, or less when the
    /// screen is too short for everything on Home.
    @State private var cardPhoto = FeaturedPhoto.height
    private static let smallestCardPhoto: CGFloat = 88

    private func go(_ next: Place) {
        withAnimation(OL.Motion.ease(0.3)) {
            topic = nil
            place = next
        }
    }
    @AppStorage(Backgrounds.key) private var backgroundChoice = ""
    @AppStorage(Theme.key) private var themeName = ""

    /// How far to fade the background under All Entries, whose words sit straight on it:
    /// not at all for a calm one, partly for a busy one, further for a loud one. No blur.
    /// Paper, Night and Time of Day bring their own calm ground.
    private var allEntriesDim: Double? {
        guard Theme(stored: themeName).ground == .chosen else { return nil }
        switch Backgrounds.traits(of: Backgrounds.look(for: backgroundChoice)).busy {
        case .calm: return nil
        case .busy: return 0.6
        case .loud: return 0.75
        }
    }
    /// Picked photos still being read in. A day is never discarded as empty while this is above zero.
    @State private var importing = 0
    @State private var editing: Day?
    /// What the day held when the editor opened, to tell a real save from a look.
    @State private var openedText = ""
    @State private var editorMode: EditorView.Mode = .fresh
    /// The editor was opened with Add More, so it opens with the keyboard up.
    @State private var addingMore = false
    /// One explicit slide drives the sheet: offset off-screen → in place, and back.
    @State private var sheetUp = false
    /// Set once the slide has landed; only then does the editor ask for the keyboard,
    /// so keyboard avoidance never reshapes the sheet mid-flight.
    @State private var sheetSettled = false
    /// The entry card's frame on screen, which the editor grows out of and returns to.
    @State private var cardFrame: CGRect = .zero
    /// Screenshot hook: `-slowSheet` stretches the open and close so they can be inspected.
    private let sheetPace: Double = ProcessInfo.processInfo.arguments.contains("-slowSheet") ? 8 : 1
    /// Local start of today; refreshed when the day rolls over so the card and list follow midnight.
    @State private var todayStart = Calendar.current.startOfDay(for: .now)
    /// The day picked in the dates row. Main shows that day's entry under the row.
    @State private var selectedDate = Calendar.current.startOfDay(for: .now)

    /// Transient, never-inserted sample days for the `-previewSavedCard` screenshot hook.
    @State private var previewDays: [Day] = []

    private var isEditing: Bool { editing != nil }
    private var today: Day? { days.first { $0.date == todayStart } }
    private var pastDays: [Day] { days.filter { $0.date < todayStart } }
    /// Today has an entry. `-wroteToday` is a screenshot hook for the headline that follows one.
    private var wroteToday: Bool {
        today?.isEmpty == false || ProcessInfo.processInfo.arguments.contains("-wroteToday")
    }

    /// Consecutive days with a line, counted back from today (or from yesterday if today
    /// hasn't been written yet).
    private var streak: Int {
        let written = Set(days.filter { !$0.isEmpty }.map(\.date))
        let calendar = Calendar.current
        var cursor = written.contains(todayStart) ? todayStart : calendar.date(byAdding: .day, value: -1, to: todayStart)!
        var count = 0
        while written.contains(cursor) {
            count += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor)!
        }
        return count
    }

    var body: some View {
        ZStack {
            AtmosphereBackground(editing: isEditing && wide == nil)

            GeometryReader { geo in
                // Duo closed: the rows below the header run under the trailing safe-area strip
                // (its camera and clock column) to the screen edge. The header stays clear of
                // the camera. Every other phone has no strip.
                let bleed = geo.size.width < OL.Metrics.wideWidth ? geo.safeAreaInsets.trailing : 0
                ScrollView {
                    VStack(spacing: 24) {
                        HomeHeader(streak: streak, logged: days.filter { !$0.isEmpty }.count, words: days.reduce(0) { $0 + SavedDayCard.wordCount($1) }, name: displayName, wroteToday: wroteToday, photo: displayPhoto, onProfile: { showProfile() })
                        DatesRow(days: days, todayStart: todayStart, selected: $selectedDate, onAll: { go(.entries) })
                            // Keeps its own height; the spare height all goes to the card.
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.trailing, -bleed)

                        // Only the selected day's entry sits under the row.
                        Group {
                            if selectedDate == todayStart {
                                PrimaryEntryCard(
                                    todayText: today?.text,
                                    onTap: { openToday(withPrompt: false) },
                                    onPrompt: { openToday(withPrompt: true) },
                                    onAdd: { openToday(withPrompt: false, adding: true) },
                                    photos: today?.sortedPhotos ?? [],
                                    // Picked from Home, the photos land in today's entry, opened to write beside them.
                                    onPhotos: { items in
                                        openToday(withPrompt: false)
                                        addPhotos(items)
                                    },
                                    onOpenPhoto: { photo in
                                        if let today { showPhoto(photo, in: today) }
                                    }
                                )
                            } else if let day = days.first(where: { $0.date == selectedDate }), !day.isEmpty {
                                SavedDayCard(
                                    day: day,
                                    onOpenPhoto: { showPhoto($0, in: day) },
                                    onAdd: { openExisting(day, adding: true) },
                                    onPhotos: { items in
                                        openExisting(day)
                                        addPhotos(items, to: day)
                                    }
                                ) { openExisting(day) }
                            } else {
                                // Nothing on that day yet: invite a line, written now but filed there.
                                PrimaryEntryCard(
                                    todayText: nil,
                                    placeholder: "Add a line for \(OLDate.shortDay.string(from: selectedDate))...",
                                    onTap: { openRetro(selectedDate, withPrompt: false) },
                                    onPrompt: { openRetro(selectedDate, withPrompt: true) },
                                    onPhotos: { items in
                                        openRetro(selectedDate, withPrompt: false)
                                        addPhotos(items)
                                    }
                                )
                            }
                        }
                        // Where the card sits on screen: the editor grows out of this frame.
                        // Held still while the editor is open, so the flight has one fixed origin.
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                            // On a wide window the card stays where it is under the editor, so it is followed there too.
                            if editing == nil || wide != nil { cardFrame = frame }
                        }
                        .padding(.horizontal, OL.Metrics.homePadding)
                        .padding(.trailing, -bleed)
                        .environment(\.cardPhotoHeight, min(cardPhoto, fullCardPhoto))
                        .id(selectedDate)
                        .transition(.opacity)

                        ForEach(previewDays) { day in
                            SavedDayCard(day: day) {}
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, OL.Metrics.homePadding)
                        }
                    }
                    .padding(.top, 39)
                    // The card fills whatever height is left and stops as far from the bottom
                    // edge of the screen as it sits from the sides.
                    // A wide window has no nav circle to clear.
                    .padding(.bottom, (wide == nil ? Self.navClearance : OL.Metrics.homePadding) - geo.safeAreaInsets.bottom)
                    // When Home is taller than the screen, the card's photos give up the
                    // difference, so the card's foot always stays clear of the nav.
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                        fitCard(height, into: geo.size.height)
                    }
                    .frame(minHeight: geo.size.height)
                }
                .scrollIndicators(.hidden)
                // No bar sits over Home, so nothing dims its top edge under the Mac window's title bar.
                .scrollEdgeEffectHidden(true, for: .top)
                // On a wide window the entry is written in place, so Home stays as it is.
                .opacity((sheetUp && wide == nil) || allUp ? 0 : 1)
                .scaleEffect(sheetUp && wide == nil ? 0.98 : 1)
                .allowsHitTesting(!isEditing && !allUp)
            }
            // Main has nothing to type in; the editor's keyboard must not resize it.
            .ignoresSafeArea(.keyboard)
            // Wide: clear of the sidebar, and of the third column or the window's edge.
            .padding(.leading, homeSides.leading)
            .padding(.trailing, homeSides.trailing)

            if allUp, let dim = allEntriesDim {
                // The background at a lower opacity, over the app's black.
                Color.black.opacity(dim)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }

            if let wide {
                // The sidebar sits under the places and anything that opens over them, so an
                // open photo or a panel covers it. Their pages leave its strip of the window clear.
                Sidebar(
                    items: Self.places,
                    selection: Binding(get: { place }, set: { go($0) }),
                    selected: topic == nil,
                    wide: wide,
                    days: days,
                    name: displayName,
                    photo: displayPhoto,
                    onTopic: { next in withAnimation(OL.Motion.ease(0.3)) { topic = next } },
                    onAll: { go(.search) },
                    onSetting: { setting in
                        switch setting {
                        case .data: showProfile(on: .data)
                        case .appearance: showProfile(on: .settings)
                        case .account: showProfile()
                        }
                    }
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                // It starts under the Mac window's three buttons (the title bar), and runs to the foot.
                .ignoresSafeArea(.container, edges: .bottom)
                .allowsHitTesting(!isEditing)

                if showsColumn, !allUp, let column = wide.columnWidth {
                    ScrollView {
                        HomeSideColumn(
                            days: days, today: todayStart, width: column,
                            onOpen: show,
                            onPhoto: { photo, day in showPhoto(photo, in: day) },
                            onPlace: { target in
                                switch target {
                                case .entries: go(.entries)
                                case .gallery: go(.gallery)
                                case .stats: go(.stats)
                                }
                            }
                        )
                        .padding(.top, 39)
                        .padding(.bottom, OL.Metrics.homePadding)
                    }
                    .scrollIndicators(.hidden)
                    .scrollEdgeEffectHidden(true, for: .top)
                    .frame(width: column)
                    .padding(.leading, wide.columnX)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .allowsHitTesting(!isEditing)
                    .transition(.opacity)
                }
            }

            if place != .home {
                Group {
                    switch place {
                    case .entries:
                        AllEntriesView(days: days, onBack: { go(.home) }) { day in
                            // The entry opens over the list, and closing it comes back here.
                            open(day)
                        }
                    case .gallery:
                        GalleryView(days: days, onBack: { go(.home) }, onOpenDay: show, busy: $galleryBusy)
                    case .search:
                        SearchView(days: days, onBack: { go(.home) }) { open($0) }
                    case .stats:
                        StatsView(days: days, onBack: { go(.home) })
                    case .home:
                        EmptyView()
                    }
                }
                .id(place)
                .environment(\.placeSides, placeSides)
                // The sidebar is how you leave a place on a wide window.
                .environment(\.placeBackHidden, wide != nil)
                // A person's or a tag's page covers the place it was opened from, which keeps its state.
                .opacity(topic == nil ? 1 : 0)
                .allowsHitTesting(topic == nil)
                .transition(.opacity)
            }

            if let topic {
                TopicView(topic: topic, days: days, onBack: { withAnimation(OL.Motion.ease(0.3)) { self.topic = nil } }) { open($0) }
                    .id(topic.id)
                    .environment(\.placeSides, placeSides)
                    .transition(.opacity)
            }

            // The nav floats at the foot of every place, and steps aside for an entry,
            // the profile, or an open photo.
            if wide == nil, !isEditing, openProfile == nil, viewing == nil, !galleryBusy {
                FloatingMenu(
                    items: Self.places,
                    selection: Binding(get: { place }, set: { go($0) }),
                    open: $navOpen, size: Self.navSize, label: "Menu", inset: Self.navInset, bottom: Self.navInset, bright: true
                )
                .transition(.opacity)
            }

            if let day = editing {
                // The editor grows out of the entry card and shrinks back into it.
                GeometryReader { geo in
                    // Open, the sheet fills the width of a standard iPhone. Only Duo (wide when
                    // open, a trailing safe-area strip when closed) keeps the card's side margins.
                    let isDuo = geo.size.width >= OL.Metrics.wideWidth || geo.safeAreaInsets.trailing > 0
                    let margin = isDuo ? OL.Metrics.homePadding : 0
                    // Closed, the editor is the entry card: scaled down to the card's width
                    // and sitting on its top edge (see `CardZoom`). Open, it is itself.
                    let space = geo.frame(in: .global)
                    let fromCard = cardFrame.width > 0
                    let editor = EditorView(
                        day: day,
                        mode: editorMode,
                        name: displayName,
                        autoFocus: (editorMode == .fresh || addingMore) && !ProcessInfo.processInfo.arguments.contains("-keyboardDown"),
                        focusReady: sheetSettled,
                        onPrompt: { requestPrompt(for: day) },
                        onSave: { addition in close(day, addition: addition) },
                        onDismiss: { addition in close(day, addition: addition) },
                        onPhotos: { items in addPhotos(items, to: day) },
                        onOpenPhoto: { showPhoto($0, in: day) }
                    )
                    if wide != nil, fromCard {
                        // Wide: the entry opens as a card the full height of the window, as the sheet
                        // is on the phone, in the entry's own column. It grows out of Home's card
                        // and shrinks back into it.
                        let top: CGFloat = 16
                        let foot = cardFrame.maxY - space.minY
                        let height = sheetUp ? max(foot - top, cardFrame.height) : cardFrame.height
                        editor
                            .frame(width: cardFrame.width, height: height)
                            .clipShape(RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
                            .position(x: cardFrame.midX - space.minX, y: foot - height / 2)
                            .opacity(sheetUp ? 1 : 0)
                            .allowsHitTesting(sheetSettled)
                    } else {
                        editor
                        .padding(.horizontal, margin)
                        // The editor takes touches once it has landed, and none on its way out.
                        .allowsHitTesting(sheetSettled)
                        .modifier(CardZoom(
                            progress: sheetUp ? 1 : 0,
                            scale: fromCard ? cardFrame.width / max(geo.size.width - 2 * margin, 1) : 0.9,
                            offset: fromCard ? CGSize(width: cardFrame.midX - space.midX, height: cardFrame.minY - space.minY) : .zero
                        ))
                    }
                }
                .transition(.identity)
                .zIndex(1)
                .onAppear {
                    withAnimation(OL.Motion.ease(OL.Motion.cardInSeconds * sheetPace)) { sheetUp = true }
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(Int((OL.Motion.cardInSeconds * 1000 + 20) * sheetPace)))
                        sheetSettled = true
                    }
                }
            }

            // Bottom drawers rise from the foot of the screen and leave the same way.
            if let profile = openProfile, wide != nil {
                // Wide: Profile, Your Data and Appearance are a panel in the middle of the window.
                Color.black.opacity(profileUp ? 0.5 : 0)
                    .ignoresSafeArea()
                    .onTapGesture(perform: hideProfile)
                    .zIndex(2)
                ProfileView(profile: profile, start: profileStart, onDone: hideProfile)
                    // As large as 480 by 640, and smaller when the window is: it scrolls inside.
                    .frame(maxWidth: 480, maxHeight: 640)
                    .clipShape(RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
                    .padding(24)
                    .opacity(profileUp ? 1 : 0)
                    .scaleEffect(profileUp ? 1 : 0.97)
                    .allowsHitTesting(profileUp)
                    .transition(.identity)
                    .zIndex(2)
                    .onAppear {
                        withAnimation(OL.Motion.drawerIn) { profileUp = true }
                    }
            } else if let profile = openProfile {
                ProfileView(profile: profile, onDone: hideProfile)
                    .drawerRise(profileUp)
                    // Only a drawer that is up takes touches, never one on its way out.
                    .allowsHitTesting(profileUp)
                    .transition(.identity)
                    .zIndex(2)
                    .onAppear {
                        withAnimation(OL.Motion.drawerIn) { profileUp = true }
                    }
            }

            if let viewing {
                // The gallery is a layer of its own: it fades in over whatever is open.
                GalleryLightbox(day: viewing.day, first: viewing.photo, onDone: hidePhoto)
                    .opacity(photoUp ? 1 : 0)
                    .allowsHitTesting(photoUp)
                    .transition(.identity)
                    .zIndex(3)
                    .onAppear {
                        withAnimation(OL.Motion.drawerIn) { photoUp = true }
                    }
            }
        }
        .environment(\.wide, wide)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { windowWidth = $0 }
        .task { applyLaunchArguments() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in refreshToday() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { refreshToday() } }
        .onChange(of: editing?.id) { if let day = editing { openedText = Self.written(day) } }
        .sensoryFeedback(OL.Motion.pageFeel, trigger: profileUp)
        .sensoryFeedback(OL.Motion.pageFeel, trigger: sheetUp)
        .sensoryFeedback(OL.Motion.pageFeel, trigger: photoUp)
        .sensoryFeedback(OL.Motion.pageFeel, trigger: place)
        .sensoryFeedback(OL.Motion.pageFeel, trigger: topic)
        // A tap on an underlined tag or person opens the page of its entries.
        .environment(\.openURL, OpenURLAction { url in
            guard let target = Mentions.target(of: url) else { return .systemAction }
            withAnimation(OL.Motion.ease(0.3)) { topic = Topic(kind: target.kind, name: target.name) }
            return .handled
        })
        .animation(.easeOut(duration: 0.2), value: isEditing || openProfile != nil || viewing != nil || galleryBusy)
        .sensoryFeedback(OL.Haptics.level1, trigger: selectedDate)
        // Another day's card is measured afresh, from full height.
        .onChange(of: selectedDate) { cardPhoto = fullCardPhoto }
        // Crossing between the phone's layout and the wide one starts the photos afresh.
        .onChange(of: wide != nil) { cardPhoto = fullCardPhoto }
    }

    /// Home's height with the card's photos at full height, against the room there is:
    /// the photos shrink by what is over, down to a floor.
    private func fitCard(_ measured: CGFloat, into room: CGFloat) {
        // A wide window starts from its own, taller photo height, and gives it up the same way
        // when the window is short.
        let whole = fullCardPhoto
        let shown = min(cardPhoto, whole)
        let full = measured + (whole - shown)
        let next = min(max(whole - max(full - room, 0), Self.smallestCardPhoto), whole)
        if abs(next - cardPhoto) > 0.5 { cardPhoto = next }
    }

    private func refreshToday() {
        let start = Calendar.current.startOfDay(for: .now)
        if selectedDate == todayStart { selectedDate = start }
        todayStart = start
    }

    /// Shows a day on Home: from the date under a photo in the gallery.
    private func show(_ day: Day) {
        selectedDate = day.date
        go(.home)
    }

    // MARK: - Profile

    private func showProfile(on page: ProfileView.Page? = nil) {
        profileStart = page
        profileUp = false
        openProfile = Profile.current(in: context)
    }

    private func hideProfile() {
        withAnimation(OL.Motion.drawerOut) { profileUp = false }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(OL.Motion.drawerOutSeconds))
            openProfile = nil
        }
    }

    // MARK: - Photos

    /// Reads picked photos into a day: the one given, or the one open in the editor.
    private func addPhotos(_ items: [PhotosPickerItem], to day: Day? = nil) {
        guard let day = day ?? editing else { return }
        importing += 1
        Task { @MainActor in
            await DayPhotos.add(items, to: day, in: context)
            importing -= 1
        }
    }

    private func showPhoto(_ photo: DayPhoto, in day: Day) {
        photoUp = false
        viewing = PhotoRef(day: day, photo: photo)
    }

    private func hidePhoto() {
        withAnimation(OL.Motion.drawerOut) { photoUp = false }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(OL.Motion.drawerOutSeconds))
            viewing = nil
        }
    }

    // MARK: - Opening

    /// The card: today's day, created on first tap. A day with a first line already opens
    /// as an existing entry (Figma 39:1801); a fresh one gets the greeting and Prompt Me.
    private func openToday(withPrompt: Bool, adding: Bool = false) {
        refreshToday()
        addingMore = adding
        let day: Day
        if let existing = today {
            day = existing
        } else {
            day = Day()
            context.insert(day)
        }
        // A day with photos but no words yet still opens fresh, with the ask to write.
        if !day.hasWriting {
            editorMode = .fresh
            if withPrompt { day.prompt = PromptPool.next(excluding: day.prompt) }
        } else {
            editorMode = .existing
            day.viewCount += 1
            if withPrompt { requestPrompt(for: day) }
        }
        present(day)
    }

    private func present(_ day: Day) {
        sheetUp = false
        sheetSettled = false
        editing = day
    }

    /// A line for a past day with nothing on it. The day is filed under that date, but its
    /// timestamp is the moment it is written.
    private func openRetro(_ date: Date, withPrompt: Bool) {
        let day: Day
        if let existing = days.first(where: { $0.date == date }) {
            day = existing
        } else {
            day = Day(date: date)
            context.insert(day)
        }
        day.createdAt = .now
        day.updatedAt = .now
        addingMore = false
        editorMode = .fresh
        if withPrompt { day.prompt = PromptPool.next(excluding: day.prompt) }
        present(day)
    }

    private func openExisting(_ day: Day, adding: Bool = false) {
        addingMore = adding
        // Views count only once the line exists; the original writing session is not a view.
        // A day of photos alone has no line yet, so it opens fresh.
        if day.hasWriting {
            day.viewCount += 1
            editorMode = .existing
        } else {
            editorMode = .fresh
        }
        present(day)
    }

    /// Prompt Me. An unanswered prompt is re-rolled; once its block has text the prompt is
    /// baked in, so a new prompted block is added below instead.
    private func requestPrompt(for day: Day) {
        let blocks = day.sortedBlocks
        if let last = blocks.last {
            if last.trimmedText.isEmpty && last.prompt != nil {
                last.prompt = PromptPool.next(excluding: last.prompt)
            } else {
                addPromptBlock(to: day, excluding: last.prompt ?? day.prompt)
            }
        } else if day.trimmedText.isEmpty {
            day.prompt = PromptPool.next(excluding: day.prompt)
        } else {
            addPromptBlock(to: day, excluding: day.prompt)
        }
        day.updatedAt = .now
    }

    private func addPromptBlock(to day: Day, excluding previous: String?) {
        let block = DayBlock(text: "", prompt: PromptPool.next(excluding: previous))
        // A prompt asked more than half an hour after the last words gets its own time.
        block.startsNewTime = !day.isOpenForWriting
        block.day = day
        context.insert(block)
    }

    // MARK: - Closing

    /// Save and swipe-down do the same thing: everything typed is already autosaved, an
    /// addendum is committed, unanswered prompt blocks are dropped, and an untouched day
    /// (unless it holds a prompt to come back to) is removed.
    /// Everything written on a day, for comparing before and after.
    private static func written(_ day: Day) -> String {
        ([day.trimmedText] + day.sortedBlocks.map(\.trimmedText) + ["\(day.sortedPhotos.count) photos"]).joined(separator: "\n")
    }

    private func close(_ day: Day, addition: String) {
        day.text = day.trimmedText
        let extra = addition.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty {
            let block = DayBlock(text: extra)
            // "Something more to add?" only shows once the last words are half an hour old.
            block.startsNewTime = true
            block.writtenAt = .now
            block.day = day
            context.insert(block)
        }
        for stale in day.sortedBlocks where stale.trimmedText.isEmpty {
            context.delete(stale)
        }
        let discard = importing == 0 && day.isEmpty && extra.isEmpty && (day.prompt == nil || !day.isToday)
        if !discard { day.updatedAt = .now }
        if !discard, !extra.isEmpty || Self.written(day) != openedText { toasts.show("Entry Saved") }

        sheetSettled = false
        withAnimation(OL.Motion.ease(OL.Motion.cardOutSeconds * sheetPace)) { sheetUp = false }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Int((OL.Motion.cardOutSeconds * 1000 + 20) * sheetPace)))
            editing = nil
            if discard { context.delete(day) }
        }
    }

    // MARK: - Debug launch arguments (used for simulator screenshots)

    private func applyLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-samplePhoto") {
            // Transient: shows the photo states without touching what is saved.
            let sample = Profile()
            sample.name = "Jonathan"
            sample.photo = UIImage(named: "avatar-placeholder")?.jpegData(compressionQuality: 0.85)
            profileUp = false
            openProfile = sample
        } else if args.contains("-openProfile") {
            showProfile()
        }
        #if DEBUG
        if let folder = Preferences.launchValue(after: "-seedPhotosFrom") { QASeed.seedPhotos(from: folder, into: context) }
        if args.contains("-seedMentions") {
            QASeed.insertIfNeeded(into: context)
            QASeed.seedMentions(into: context)
        }
        if args.contains("-openPhoto") {
            // Screenshot hook: today's featured photo in its sheet, once the seeded day is in.
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                if let day = today, let photo = day.featuredPhoto { showPhoto(photo, in: day) }
            }
        }
        #endif
        if let value = Preferences.launchValue(after: "-openTopic") {
            // Screenshot hook: `-openTopic tag:coffee` or `-openTopic person:Priya`.
            let parts = value.split(separator: ":", maxSplits: 1).map(String.init)
            if parts.count == 2, let kind = Mentions.Kind(rawValue: parts[0]) { topic = Topic(kind: kind, name: parts[1]) }
        }
        if args.contains("-seedPastDays") { QASeed.insertIfNeeded(into: context) }
        if args.contains("-removeSeededDays") { QASeed.remove(from: context) }
        if let seconds = Preferences.launchValue(after: "-closeEditorAfter").flatMap(Double.init) {
            // Screenshot hook: the same as tapping the tick after a pause.
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(seconds))
                if let day = editing { close(day, addition: "") }
            }
        }
        if args.contains("-typeAhead"), let first = pastDays.first(where: { !$0.isEmpty }) {
            // Screenshot hook: a past entry, open to add to, with the keyboard up.
            openExisting(first, adding: true)
        } else if args.contains("-openEditor") {
            openToday(withPrompt: args.contains("-withPrompt"))
        } else if args.contains("-openFirstEntry"), let first = pastDays.first {
            openExisting(first)
        }
        if let i = args.firstIndex(of: "-selectDaysAgo"), i + 1 < args.count, let n = Int(args[i + 1]) {
            selectedDate = Calendar.current.date(byAdding: .day, value: -n, to: todayStart) ?? todayStart
        }
        if args.contains("-previewSavedCard") {
            let sample = Day(date: .now.addingTimeInterval(-3 * 86_400))
            sample.text = "Today I worked on this app idea called one line. I have a tendency to start things, and not finish them, but this one I want to finish, at least for myself."
            previewDays = [sample]
        }
    }
}

#Preview {
    MainView()
        .modelContainer(for: [Day.self, DayBlock.self, DayPhoto.self, Profile.self], inMemory: true)
        .environment(AppleAccount())
        .environment(ToastCenter())
        .environment(People())
}
