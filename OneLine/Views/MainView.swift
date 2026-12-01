import SwiftUI
import SwiftData

struct MainView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Day.date, order: .reverse) private var days: [Day]

    @AppStorage("displayName") private var displayName = "Jonathan"
    @State private var editing: Day?
    @State private var editorMode: EditorView.Mode = .fresh
    /// One explicit slide drives the sheet: offset off-screen → in place, and back.
    @State private var sheetUp = false
    /// Set once the slide has landed; only then does the editor ask for the keyboard,
    /// so keyboard avoidance never reshapes the sheet mid-flight.
    @State private var sheetSettled = false
    /// Local start of today; refreshed when the day rolls over so the card and list follow midnight.
    @State private var todayStart = Calendar.current.startOfDay(for: .now)
    /// The day picked in the dates row. Main shows that day's entry under the row.
    @State private var selectedDate = Calendar.current.startOfDay(for: .now)

    /// Transient, never-inserted sample days for the `-previewSavedCard` screenshot hook.
    @State private var previewDays: [Day] = []

    private var isEditing: Bool { editing != nil }
    private var today: Day? { days.first { $0.date == todayStart } }
    private var pastDays: [Day] { days.filter { $0.date < todayStart } }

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
            AtmosphereBackground(editing: isEditing)

            GeometryReader { geo in
                // Duo closed: the rows below the header run under the trailing safe-area strip
                // (its camera and clock column) to the screen edge. The header stays clear of
                // the camera. Every other phone has no strip.
                let bleed = geo.size.width < OL.Metrics.wideWidth ? geo.safeAreaInsets.trailing : 0
                ScrollView {
                    VStack(spacing: 24) {
                        HomeHeader(streak: streak, name: displayName)
                        DatesRow(days: days, todayStart: todayStart, selected: $selectedDate)
                            // Keeps its own height; the spare height all goes to the card.
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.trailing, -bleed)

                        // Only the selected day's entry sits under the row.
                        Group {
                            if selectedDate == todayStart {
                                PrimaryEntryCard(
                                    todayText: today?.text,
                                    onTap: { openToday(withPrompt: false) },
                                    onPrompt: { openToday(withPrompt: true) }
                                )
                            } else if let day = days.first(where: { $0.date == selectedDate }), !day.isEmpty {
                                SavedDayCard(day: day) { openExisting(day) }
                            } else {
                                // Nothing on that day yet: invite a line, written now but filed there.
                                PrimaryEntryCard(
                                    todayText: nil,
                                    placeholder: "Add a line for \(OLDate.shortDay.string(from: selectedDate))...",
                                    onTap: { openRetro(selectedDate, withPrompt: false) },
                                    onPrompt: { openRetro(selectedDate, withPrompt: true) }
                                )
                            }
                        }
                        .padding(.horizontal, OL.Metrics.homePadding)
                        .padding(.trailing, -bleed)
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
                    .padding(.bottom, OL.Metrics.homePadding - geo.safeAreaInsets.bottom)
                    .frame(minHeight: geo.size.height)
                }
                .scrollIndicators(.hidden)
                .opacity(sheetUp ? 0 : 1)
                .scaleEffect(sheetUp ? 0.98 : 1)
                .allowsHitTesting(!isEditing)
            }
            // Main has nothing to type in; the editor's keyboard must not resize it.
            .ignoresSafeArea(.keyboard)

            if let day = editing {
                EditorView(
                    day: day,
                    mode: editorMode,
                    name: displayName,
                    autoFocus: editorMode == .fresh && !ProcessInfo.processInfo.arguments.contains("-keyboardDown"),
                    focusReady: sheetSettled,
                    onPrompt: { requestPrompt(for: day) },
                    onSave: { addition in close(day, addition: addition) },
                    onDismiss: { addition in close(day, addition: addition) }
                )
                .offset(y: sheetUp ? 0 : UIScreen.main.bounds.height)
                .transition(.identity)
                .zIndex(1)
                .onAppear {
                    withAnimation(.spring(duration: 0.45, bounce: 0.08)) { sheetUp = true }
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(480))
                        sheetSettled = true
                    }
                }
            }
        }
        .task { applyLaunchArguments() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in refreshToday() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { refreshToday() } }
    }

    private func refreshToday() {
        let start = Calendar.current.startOfDay(for: .now)
        if selectedDate == todayStart { selectedDate = start }
        todayStart = start
    }

    // MARK: - Opening

    /// The card: today's day, created on first tap. A day with a first line already opens
    /// as an existing entry (Figma 39:1801); a fresh one gets the greeting and Prompt Me.
    private func openToday(withPrompt: Bool) {
        refreshToday()
        let day: Day
        if let existing = today {
            day = existing
        } else {
            day = Day()
            context.insert(day)
        }
        if day.isEmpty {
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
        editorMode = .fresh
        if withPrompt { day.prompt = PromptPool.next(excluding: day.prompt) }
        present(day)
    }

    private func openExisting(_ day: Day) {
        // Views count only once the line exists; the original writing session is not a view.
        day.viewCount += 1
        editorMode = .existing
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
        block.day = day
        context.insert(block)
    }

    // MARK: - Closing

    /// Save and swipe-down do the same thing: everything typed is already autosaved, an
    /// addendum is committed, unanswered prompt blocks are dropped, and an untouched day
    /// (unless it holds a prompt to come back to) is removed.
    private func close(_ day: Day, addition: String) {
        day.text = day.trimmedText
        let extra = addition.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty {
            let block = DayBlock(text: extra)
            block.day = day
            context.insert(block)
        }
        for stale in day.sortedBlocks where stale.trimmedText.isEmpty {
            context.delete(stale)
        }
        let discard = day.isEmpty && extra.isEmpty && (day.prompt == nil || !day.isToday)
        if !discard { day.updatedAt = .now }

        sheetSettled = false
        withAnimation(.spring(duration: 0.4, bounce: 0)) { sheetUp = false }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(420))
            editing = nil
            if discard { context.delete(day) }
        }
    }

    // MARK: - Debug launch arguments (used for simulator screenshots)

    private func applyLaunchArguments() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-seedPastDays") { QASeed.insertIfNeeded(into: context) }
        if args.contains("-removeSeededDays") { QASeed.remove(from: context) }
        if args.contains("-openEditor") {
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
        .modelContainer(for: [Day.self, DayBlock.self], inMemory: true)
}
