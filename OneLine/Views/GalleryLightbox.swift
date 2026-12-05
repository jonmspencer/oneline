import SwiftData
import SwiftUI

/// A day's photos as a layer of their own, over Home or over an open entry: whatever is
/// behind stays there, blurred and dimmed. One photo at a time, or every photo in a grid;
/// a tap on a photo in the grid opens it.
struct GalleryLightbox: View {
    @Environment(\.modelContext) private var context
    @Environment(ToastCenter.self) private var toasts

    let day: Day
    /// The photo to open on.
    let first: DayPhoto
    let onDone: () -> Void

    @State private var current: UUID?
    /// `-galleryGrid` is a screenshot hook.
    @State private var grid = ProcessInfo.processInfo.arguments.contains("-galleryGrid")
    /// Remove Photo only asks. The photo goes when the red button in the drawer is held.
    /// `-confirmRemove` is a screenshot hook.
    @State private var confirmingRemove = ProcessInfo.processInfo.arguments.contains("-confirmRemove")

    private var photos: [DayPhoto] { day.sortedPhotos }
    private var index: Int { photos.firstIndex { $0.id == current } ?? 0 }
    private var shown: DayPhoto? { photos.indices.contains(index) ? photos[index] : nil }

    /// What sits on the layer: white type, and panes of faint white for its controls.
    private static let surface = Surface(
        isDark: true, ink: .white, hairline: .white.opacity(0.25),
        placeholder: .white.opacity(0.5), faint: .white.opacity(0.3),
        solid: pane, onSolid: .white, ghost: pane,
        destructive: Color(hex: 0xFF6B6B)
    )
    private static let pane = Plate(tint: .white.opacity(0.14), rim: true)

    var body: some View {
        ZStack {
            Glass(tint: Color.black.opacity(0.45), blur: 60, shape: Rectangle())
                .ignoresSafeArea()

            VStack(spacing: 0) {
                bar
                    .padding(.horizontal, OL.Metrics.sheetPadding)
                if grid { wall } else { single }
            }
            .foregroundStyle(OL.Colors.ink)
            .onSurface(Self.surface)

            if confirmingRemove {
                DeleteDrawer(
                    title: "Remove this photo?",
                    detail: "Your photo library keeps the original.",
                    hold: "Hold to Remove",
                    onDelete: remove,
                    onCancel: { confirmingRemove = false }
                )
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: confirmingRemove)
        .animation(OL.Motion.ease(0.25), value: grid)
        .sensoryFeedback(OL.Haptics.level1, trigger: grid)
        .onAppear { if current == nil { current = first.id } }
        #if DEBUG
        .task {
            // Test hook: `-featureIndex 2` features the photo at that position a few seconds
            // after the layer opens, exactly as Make Featured does.
            guard let n = Preferences.launchValue(after: "-featureIndex").flatMap(Int.init) else { return }
            try? await Task.sleep(for: .seconds(2))
            guard photos.indices.contains(n) else { return }
            current = photos[n].id
            try? await Task.sleep(for: .seconds(1.5))
            feature()
        }
        #endif
    }

    // MARK: - Top bar

    private var bar: some View {
        ZStack {
            // The day over the grid; over one photo, which of them it is.
            Text(grid ? OLDate.day.string(from: day.date) : "\(index + 1) of \(photos.count)")
                .font(OL.text(14))
            HStack {
                // Back at the left, as on every page that rose over another.
                BackButton(action: onDone)
                Spacer()
                // Grid, or one at a time: the side in use is white.
                HStack(spacing: 0) {
                    side("icon-grid", "Grid", on: grid) { grid = true }
                    side("icon-single", "One at a time", on: !grid) { grid = false }
                }
                .padding(4)
                .background { Plated(plate: Self.pane, shape: Capsule()) }
            }
        }
    }

    private func side(_ icon: String, _ name: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(icon)
                .resizable()
                .frame(width: 20, height: 20)
                .foregroundStyle(on ? Color.black : Color.white)
                .frame(width: 44, height: 40)
                .background { if on { Capsule().fill(.white) } }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: - One at a time

    private var single: some View {
        GeometryReader { geo in
            // Each photo whole, never cropped, as large as the screen allows: the full
            // width, and all the height between the bar and the two buttons.
            let width = max(geo.size.width, 1)
            let height = max(geo.size.height - 72, 1)
            VStack(alignment: .leading, spacing: 0) {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(photos) { photo in
                            PhotoImage(photo: photo, fills: false)
                                .frame(width: width, height: height)
                                .id(photo.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $current)
                .scrollIndicators(.hidden)
                .frame(height: height)

                HStack(spacing: 8) {
                    if index != 0 {
                        PillButton(title: "Make Featured", icon: "icon-star", action: feature)
                    }
                    PillButton(title: "Remove Photo", icon: "icon-trash") {
                        AppleDiagnostics.record("photoRemoveAsked", ["position": index + 1, "of": photos.count])
                        confirmingRemove = true
                    }
                }
                .padding(.horizontal, OL.Metrics.sheetPadding)
                .padding(.top, 16)
            }
        }
    }

    // MARK: - Grid

    /// Two columns of every photo, tall and square by turns.
    private var wall: some View {
        GeometryReader { geo in
            let width = max((geo.size.width - 2 * OL.Metrics.sheetPadding - 6) / 2, 1)
            ScrollView {
                HStack(alignment: .top, spacing: 6) {
                    column(0, width: width)
                    column(1, width: width)
                }
                .padding(.horizontal, OL.Metrics.sheetPadding)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func column(_ side: Int, width: CGFloat) -> some View {
        let mine = Array(photos.enumerated()).filter { $0.offset % 2 == side }
        return VStack(spacing: 6) {
            ForEach(mine, id: \.element.id) { position, photo in
                // Each column starts on the other shape, so the rows never line up.
                let tall = (position / 2 + side) % 2 == 0
                Button {
                    current = photo.id
                    grid = false
                } label: {
                    PhotoImage(photo: photo)
                        .frame(width: width, height: tall ? width * 4 / 3 : width)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(alignment: .topLeading) {
                            if position == 0 {
                                HStack(spacing: 4) {
                                    Image("icon-star")
                                        .resizable()
                                        .frame(width: 16, height: 16)
                                    Text("Featured")
                                        .font(OL.text(14))
                                }
                                .foregroundStyle(.white)
                                .padding(.leading, 8)
                                .padding(.trailing, 10)
                                .frame(height: 28)
                                .background(Color.black.opacity(0.6), in: Capsule())
                                .padding(8)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Photo \(position + 1)")
            }
        }
    }

    // MARK: - Actions

    private func feature() {
        guard let shown else { return }
        AppleDiagnostics.record("photoFeatured", ["position": index + 1, "of": photos.count])
        DayPhotos.feature(shown)
        current = shown.id
        toasts.show("Photo Featured")
    }

    private func remove() {
        confirmingRemove = false
        guard let shown else { return }
        let all = photos
        AppleDiagnostics.record("photoRemoved", ["position": index + 1, "of": all.count])
        // Land on the photo that takes its place, or the one before when it was the last.
        let neighbour = index + 1 < all.count ? all[index + 1] : (index > 0 ? all[index - 1] : nil)
        DayPhotos.remove(shown, in: context)
        toasts.show("Photo Removed", feel: .light)
        if let neighbour { current = neighbour.id } else { onDone() }
    }
}
