import PhotosUI
import SwiftUI
import SwiftData

/// The white sheet that slides over the atmosphere.
///
/// A day is a sequence of blocks: the first line, then any later blocks. Each block can
/// carry a prompt. A prompt stays re-rollable only until its block has text; after that it
/// is baked in and the refresh button goes away. Prompt Me on a written line adds a new
/// prompted block below it.
///
/// Modes:
/// - `.fresh`: today, nothing written yet — greeting header, placeholder, Prompt Me pill,
///   date / time footer.
/// - `.existing`: a day with a first line, today or past — no header text, its date at the
///   top, stats footer. The latest block stays open for half an hour after its last words, on its own day; otherwise a
///   dated break and "Something more to add?" appear. Past midnight the break is immediate.
struct EditorView: View {
    enum Mode { case fresh, existing }

    @Environment(\.modelContext) private var context
    @Environment(\.look) private var look
    @Bindable var day: Day
    let mode: Mode
    let name: String
    var autoFocus: Bool = true
    /// Flipped by the presenter once the sheet has landed; the keyboard is requested then.
    var focusReady: Bool = false
    let onPrompt: () -> Void
    /// Called with the addendum text (possibly empty) when the user saves or dismisses.
    let onSave: (String) -> Void
    let onDismiss: (String) -> Void
    /// Photos picked with Add Photos, and a tap on one in the strip.
    var onPhotos: ([PhotosPickerItem]) -> Void = { _ in }
    var onOpenPhoto: (DayPhoto) -> Void = { _ in }

    @State private var focus: Field?
    /// `-typeAhead "#co"` is a screenshot hook: the addendum starts with those words in it.
    @State private var addition = Preferences.launchValue(after: "-typeAhead") ?? ""
    @State private var dragOffset: CGFloat = 0
    @State private var greeting = ""
    /// Last moment of active editing, while a field is focused. Drives `journaledSeconds`.
    @State private var lastActivity: Date?
    /// The tag or person being typed, wherever the caret is, for the suggestions.
    @State private var mentions = MentionBridge()

    enum Field: Hashable { case line, block(UUID), addition }

    /// True only while the software keyboard is actually on screen. Focus alone is not enough:
    /// with a hardware keyboard (or the simulator's) the field is focused but nothing covers
    /// the bottom row, so the date / time footer must stay.
    @State private var keyboardUp = false

    var body: some View {
        // The header stays put at the top of the sheet, so the tick is always in reach.
        // Content and bottom row scroll under it as one entry. On a short entry the bottom
        // row still sits at the foot of the sheet, thanks to the minimum height.
        VStack(spacing: 0) {
            header
                .padding(.bottom, 16)
                .overlay(alignment: .bottom) { Hairline() }
                .contentShape(Rectangle())
                .highPriorityGesture(dismissDrag)
                .padding(.horizontal, OL.Metrics.sheetPadding)

            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 0) {
                        content

                        Spacer(minLength: 0)

                        bottomRow
                            .ridesSheetFoot()
                    }
                    // The sheet's side padding sits inside the scroll, so the photo strip can
                    // run through it to the sheet's edges.
                    .padding(.horizontal, OL.Metrics.sheetPadding)
                    .frame(minHeight: geo.size.height)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .defaultScrollAnchor(.top)
            }

            // Tags and people to finish the word with, just above the keyboard.
            MentionSuggestions(bridge: mentions)
                .animation(.easeOut(duration: 0.15), value: mentions.typing)
        }
        // While the sheet grows out of the entry card, the contents travel with its
        // edges (see `CardMorph`). At rest both offsets are zero.
        .ridesSheetTop()
        .padding(.top, OL.Metrics.sheetPadding)
        .padding(.bottom, keyboardUp ? 16 : 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onSurface(look.sheet)
        .background {
            // The card carries on behind the keyboard, so the keyboard's rounded corners
            // sit on the sheet instead of the atmosphere.
            SheetPlate()
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .offset(y: dragOffset)
        .animation(.easeOut(duration: 0.2), value: keyboardUp)
        .onAppear { greeting = Greetings.random(for: name) }
        .onChange(of: focusReady) { _, ready in
            if ready && autoFocus && focus == nil {
                if mode == .fresh {
                    focus = .line
                } else if latestBlockIsOpen {
                    // Still inside the latest block's hours: carry on where the writing stopped.
                    focus = blocks.last.map { .block($0.id) } ?? .line
                } else {
                    focus = .addition
                }
            }
        }
        .onChange(of: blocks.count) { old, new in
            // A freshly added prompted block takes the cursor.
            if new > old, let last = blocks.last { focus = .block(last.id) }
        }
        .onChange(of: focus) { _, now in
            if now == nil { settleActivity() } else { lastActivity = .now }
        }
        .onChange(of: day.text) { noteActivity() }
        .onChange(of: addition) { noteActivity() }
        .onDisappear { settleActivity() }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            keyboardUp = Self.keyboardCovers(note)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardUp = false
        }
    }

    /// A software keyboard is up when its end frame overlaps the screen by more than a
    /// hardware-keyboard accessory strip would.
    private static func keyboardCovers(_ note: Notification) -> Bool {
        guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return false }
        let screen = UIScreen.main.bounds
        let overlap = screen.maxY - frame.minY
        return frame.intersects(screen) && overlap > 100
    }

    // MARK: - Blocks

    /// Blocks written before `DayBlock.startsNewTime` was kept were split six hours apart
    /// from their starts. They keep that, so older entries look as they always did.
    private static let olderWindow: TimeInterval = 6 * 60 * 60

    private var blocks: [DayBlock] { day.sortedBlocks }

    private var latestBlockStart: Date { day.lastWrittenAt }

    /// Writing within half an hour of the last words carries on; after that, or past
    /// midnight, a new timestamp line opens below (see `Day.isOpenForWriting`).
    private var latestBlockIsOpen: Bool { day.isOpenForWriting }

    /// The date of the block just above addition `index` — the entry itself for the first one.
    private func blockDate(before index: Int) -> Date {
        index == 0 ? day.createdAt : blocks[index - 1].createdAt
    }

    /// A block started inside the previous block's window, on the same day, is a continuation.
    private func needsBreak(at index: Int) -> Bool {
        if let decided = blocks[index].startsNewTime { return decided }
        let previous = blockDate(before: index)
        let start = blocks[index].createdAt
        return !sameDay(start, previous) || start.timeIntervalSince(previous) >= Self.olderWindow
    }

    private func sameDay(_ a: Date, _ b: Date) -> Bool {
        Calendar.current.isDate(a, inSameDayAs: b)
    }

    /// Prompts belong to the day they were asked; once the day is over they are dropped.
    /// A line being written now for a past day is still "today" in that sense.
    private var showsPrompts: Bool {
        mode == .fresh || day.isToday
    }

    // MARK: - Content

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            if mode == .existing {
                DateTimeFooter(date: day.createdAt, hairline: false)
                    .padding(.bottom, 16)
            }

            if showsPrompts, let prompt = day.prompt {
                promptRow(prompt, canRefresh: day.trimmedText.isEmpty, refresh: onPrompt) {
                    day.prompt = nil
                }
                .padding(.bottom, 16)
            }
            lineField
                .padding(.bottom, 23)

            ForEach(Array(blocks.enumerated()), id: \.element.id) { index, block in
                if needsBreak(at: index) {
                    DateTimeFooter(date: block.createdAt, showsDate: !sameDay(block.createdAt, blockDate(before: index)))
                        .padding(.bottom, 16)
                }
                if showsPrompts, let prompt = block.prompt {
                    promptRow(prompt, canRefresh: block.trimmedText.isEmpty, refresh: {
                        block.prompt = PromptPool.next(excluding: prompt)
                    }, remove: {
                        // An unanswered prompted block with its prompt gone is nothing; drop it.
                        if block.trimmedText.isEmpty { context.delete(block) } else { block.prompt = nil }
                    })
                    .padding(.bottom, 16)
                }
                BlockField(block: block, focus: $focus, placeholder: mode == .fresh ? "Write just one line..." : "", mentions: mentions, onEdit: noteActivity)
                    .padding(.bottom, 23)
            }

            // The day's photos, under everything written so far.
            let photos = day.sortedPhotos
            if !photos.isEmpty {
                PhotoStrip(photos: photos, onOpen: onOpenPhoto)
                    .padding(.bottom, 24)
            }

            if mode == .existing && !latestBlockIsOpen {
                TimelineView(.everyMinute) { context in
                    DateTimeFooter(date: context.date, showsDate: !sameDay(context.date, latestBlockStart))
                }
                .padding(.bottom, 16)
                LineEditor(text: $addition, tag: Field.addition, focus: $focus, placeholder: "Something more to add?", placeholderColor: OL.Colors.faint, mentions: mentions)
                    .padding(.bottom, 24)
            }
        }
        .padding(.top, mode == .fresh ? 16 : 0)
        .animation(.easeOut(duration: 0.25), value: day.prompt)
        .animation(.easeOut(duration: 0.25), value: blocks.count)
        .contentShape(Rectangle())
        .onTapGesture { if focus == nil { focus = .line } }
    }

    /// Bubble plus, while the prompt is still unanswered, a refresh and an X. Once baked in
    /// the buttons go but the bubble keeps its width.
    private func promptRow(_ prompt: String, canRefresh: Bool, refresh: @escaping () -> Void, remove: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: 8) {
            PromptBubble(text: prompt)
            if canRefresh {
                CircleIconButton(icon: "icon-refresh", style: .outlined, action: refresh)
                CircleIconButton(icon: "icon-x", style: .outlined, action: remove)
            } else {
                Color.clear.frame(width: OL.Metrics.circleButton * 2 + 8, height: OL.Metrics.circleButton)
            }
        }
        .transition(.opacity)
    }

    private var lineField: some View {
        LineEditor(text: $day.text, tag: Field.line, focus: $focus, placeholder: mode == .fresh ? "Write just one line..." : "", mentions: mentions)
            .onChange(of: day.text) {
                day.updatedAt = .now
                day.writtenAt = .now
            }
    }

    // MARK: - Chrome

    private var header: some View {
        HStack {
            Color.clear.frame(width: OL.Metrics.circleButton, height: OL.Metrics.circleButton)
            Spacer()
            if mode == .fresh {
                Text(greeting)
                    .font(OL.text(14))
                    .foregroundStyle(OL.Colors.ink)
            }
            Spacer()
            CircleIconButton(icon: "icon-check", style: .filled) {
                focus = nil
                onSave(addition)
            }
        }
    }

    @ViewBuilder
    private var bottomRow: some View {
        if mode == .fresh {
            TimelineView(.everyMinute) { context in
                PromptBottomRow(date: context.date, showsDateTime: !keyboardUp, onPrompt: onPrompt, onPhotos: onPhotos)
            }
        } else {
            // An existing entry already shows its date at the top, and a date never appears
            // twice on one entry — so the bottom row is the stats footer. While the latest
            // block is still open (Figma 39:1801) Prompt Me stays and only journaled time shows.
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    if latestBlockIsOpen {
                        PillButton(title: "Prompt Me", icon: "icon-lightbulb", action: onPrompt)
                    }
                    AddPhotosPill(onPick: onPhotos)
                }
                if !keyboardUp {
                    StatsFooter(
                        journaledSeconds: day.journaledSeconds,
                        viewCount: day.viewCount,
                        showsViews: !latestBlockIsOpen
                    )
                    .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var dismissDrag: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                dragOffset = max(0, value.translation.height)
            }
            .onEnded { value in
                if value.translation.height > 120 || value.predictedEndTranslation.height > 260 {
                    focus = nil
                    onDismiss(addition)
                } else {
                    withAnimation(.spring(duration: 0.3)) { dragOffset = 0 }
                }
            }
    }

    // MARK: - Active editing time

    /// Seconds between keystrokes while focused, with long pauses capped so an editor
    /// left open on the desk doesn't count.
    private static let idleCap: TimeInterval = 120

    private func noteActivity() {
        let now = Date.now
        if let last = lastActivity {
            day.journaledSeconds += min(now.timeIntervalSince(last), Self.idleCap)
        }
        lastActivity = now
    }

    private func settleActivity() {
        if let last = lastActivity {
            day.journaledSeconds += min(Date.now.timeIntervalSince(last), Self.idleCap)
        }
        lastActivity = nil
    }
}

/// A later block, editable in place.
private struct BlockField: View {
    @Bindable var block: DayBlock
    @Binding var focus: EditorView.Field?
    var placeholder: String = ""
    var mentions: MentionBridge?
    var onEdit: () -> Void = {}

    var body: some View {
        LineEditor(text: $block.text, tag: EditorView.Field.block(block.id), focus: $focus, placeholder: placeholder, mentions: mentions)
            .onChange(of: block.text) {
                block.writtenAt = .now
                onEdit()
            }
    }
}
