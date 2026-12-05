import SwiftUI

/// Settings, opened from Profile: the theme, and under it (for the themes that sit over
/// one) the background behind every screen, picked from the bundled videos and the drawn
/// gradient.
struct SettingsView: View {
    let onBack: () -> Void
    let onDone: () -> Void

    @AppStorage(Theme.key) private var themeName = ""
    @AppStorage(Backgrounds.key) private var choice = ""

    private var theme: Theme { Theme(stored: themeName) }
    private var current: Backgrounds.Look { Backgrounds.look(for: choice) }

    private func pick(_ look: Backgrounds.Look) { choice = Backgrounds.choice(for: look) }

    /// "Dark Lines Mix": the video's name, then Mix.
    private func mixName(_ video: URL) -> String { "\(Backgrounds.name(of: video)) Mix" }

    var body: some View {
        SheetScaffold(title: "Appearance") {
            BackButton(action: onBack)
        } trailing: {
            CircleIconButton(icon: "icon-check", style: .filled, action: onDone)
        } content: {
            // One scroll, for small phones. It runs to the sheet's edges, so the row of
            // backgrounds inside it can too.
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    heading("Theme")
                        .padding(.top, 24)

                    // Three across, at the same pitch as the backgrounds under them.
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(PickTile<EmptyView>.size.width), spacing: 8), count: 3), alignment: .leading, spacing: 20) {
                        ForEach(Theme.allCases) { option in
                            PickTile(name: option.name, isOn: option == theme) {
                                themeName = option.rawValue
                            } preview: {
                                ThemePreview(theme: option, background: current)
                            }
                        }
                    }

                    // Paper, Night and Time of Day bring their own ground.
                    if theme.ground == .chosen {
                        heading("Background")
                            .padding(.top, 32)

                        // The same row as an entry's photos: tiles that run off the sheet's edges.
                        ScrollView(.horizontal) {
                            HStack(alignment: .top, spacing: 8) {
                                ForEach(Backgrounds.videos, id: \.self) { video in
                                    PickTile(name: Backgrounds.name(of: video), isOn: current == .video(video)) {
                                        pick(.video(video))
                                    } preview: {
                                        BackgroundPreview(look: .video(video))
                                    }
                                }
                                PickTile(name: "Gradient", isOn: current == .still) {
                                    pick(.still)
                                } preview: {
                                    BackgroundPreview(look: .still)
                                }
                                // The videos that come as a mix, multiplied over the gradient.
                                ForEach(Backgrounds.videos.filter { Backgrounds.mixes.contains($0.lastPathComponent) }, id: \.self) { video in
                                    PickTile(name: mixName(video), isOn: current == .blend(video)) {
                                        pick(.blend(video))
                                    } preview: {
                                        BackgroundPreview(look: .blend(video))
                                    }
                                }
                            }
                            .padding(.horizontal, OL.Metrics.sheetPadding)
                        }
                        .scrollIndicators(.hidden)
                        .padding(.horizontal, -OL.Metrics.sheetPadding)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, OL.Metrics.sheetPadding)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .padding(.horizontal, -OL.Metrics.sheetPadding)
            .sensoryFeedback(OL.Haptics.level1, trigger: choice)
            .sensoryFeedback(OL.Haptics.level1, trigger: themeName)
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(OL.text(14))
            .foregroundStyle(OL.Colors.ink)
            .padding(.bottom, 12)
    }
}

/// One thing to pick, a theme or a background: its preview, its name under it, and a
/// check on the one in use.
private struct PickTile<Preview: View>: View {
    let name: String
    let isOn: Bool
    let action: () -> Void
    @ViewBuilder var preview: () -> Preview

    /// The photo strip's tile, a size down, so three fit across a phone without scrolling.
    static var size: CGSize { CGSize(width: 110, height: 147) }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                preview()
                    .allowsHitTesting(false)
                    .frame(width: Self.size.width, height: Self.size.height)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        if isOn {
                            // White with a black check whatever the theme: it sits on a picture.
                            Image("icon-check")
                                .resizable()
                                .frame(width: 16, height: 16)
                                .foregroundStyle(Color.black)
                                .frame(width: 28, height: 28)
                                .background(Color.white, in: Circle())
                                .padding(8)
                        }
                    }
                Text(name)
                    .font(OL.text(14))
                    .foregroundStyle(OL.Colors.ink)
                    .lineLimit(1)
            }
            // The whole tile is the target. Without this a preview that ignores touches
            // (the drawn gradient does) swallows the tap and only the name responds.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// A still of a background, as its tile shows it.
private struct BackgroundPreview: View {
    let look: Backgrounds.Look

    var body: some View {
        switch look {
        case .still:
            AtmosphereBackground(showing: Backgrounds.still)
        case .video(let video):
            VideoPoster(url: video)
        case .blend(let video):
            // The video multiplied over the gradient, as the mix plays it.
            ZStack {
                AtmosphereBackground(showing: Backgrounds.still)
                VideoPoster(url: video, mixed: true)
            }
        }
    }
}

/// A small picture of Home in a theme: its ground, the headline, the profile picture, the
/// dates and the entry card, each in that theme's own fill.
private struct ThemePreview: View {
    let theme: Theme
    /// The background Classic and Glass sit over.
    let background: Backgrounds.Look

    var body: some View {
        let look = theme.look
        ZStack(alignment: .topLeading) {
            switch theme.ground {
            case .chosen: BackgroundPreview(look: background)
            case .flat(let color): color
            case .sky: Sky()
            }

            // The headline.
            line(look.backdrop.ink, width: 44, height: 5).offset(x: 10, y: 20)
            line(look.backdrop.ink, width: 30, height: 5).offset(x: 10, y: 30)

            // The profile picture.
            plate(look.tile, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .frame(width: 22, height: 22)
                .offset(x: 78, y: 16)

            // The dates, ending on today.
            ForEach(0..<5, id: \.self) { index in
                plate(index == 4 ? look.dateSelected : look.dateEntry, in: Circle())
                    .frame(width: 13, height: 13)
                    .offset(x: 10 + CGFloat(index) * 17, y: 54)
            }

            // The entry card: two lines and the pill.
            ZStack(alignment: .topLeading) {
                plate(look.card.plate, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                line(look.card.ink, width: 62, height: 4).offset(x: 9, y: 11)
                line(look.card.ink, width: 44, height: 4).offset(x: 9, y: 20)
                line(look.card.solid.tint, width: 34, height: 10).offset(x: 9, y: 41)
            }
            .frame(width: 94, height: 61)
            .offset(x: 8, y: 78)
        }
    }

    private func line(_ color: Color, width: CGFloat, height: CGFloat) -> some View {
        Capsule().fill(color).frame(width: width, height: height)
    }

    /// A plate at this size: its tint and its edge, without the blur a full-size one has.
    private func plate<S: InsettableShape>(_ plate: Plate, in shape: S) -> some View {
        ZStack {
            shape.fill(plate.tint)
            if let edge = plate.edge {
                shape.strokeBorder(edge, lineWidth: 1)
            }
            if plate.rim {
                shape.strokeBorder(Color.white.opacity(0.55), lineWidth: 1)
            }
        }
    }
}

/// A still from a background video, with the same shade the video carries when it plays.
private struct VideoPoster: View {
    let url: URL
    /// The still multiplied over what is behind it, as the mix plays it.
    var mixed = false

    @State private var frame: UIImage?

    var body: some View {
        (mixed ? Color.clear : Color.black)
            .overlay {
                if let frame {
                    Image(uiImage: frame)
                        .resizable()
                        .scaledToFill()
                        .blendMode(mixed ? .multiply : .normal)
                }
            }
            .overlay {
                if !mixed, Backgrounds.shaded.contains(url.lastPathComponent) {
                    LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                }
            }
            .clipped()
            .task(id: url) { frame = await Backgrounds.poster(for: url) }
    }
}
