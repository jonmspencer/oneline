import PhotosUI
import SwiftUI

/// The profile picture and its one control. Empty, it is a dashed tile with a plus: a tap
/// goes straight to the photo picker. With a photo, a tap opens a small menu to choose
/// another or remove it. The picker is the system one, so no permission is asked.
struct PhotoControl: View {
    @Binding var photo: Data?

    @State private var menuOpen = ProcessInfo.processInfo.arguments.contains("-photoMenu")   // screenshot hook
    @State private var picked: PhotosPickerItem?
    @Environment(\.surface) private var surface

    /// The tile's size against the standard 98pt; its corners grow with it. Profile shows it larger.
    var scale: CGFloat = 1

    static let side: CGFloat = 98
    private var side: CGFloat { Self.side * scale }
    private var radius: CGFloat { OL.Metrics.surfaceRadius * scale }

    var body: some View {
        Group {
            if let photo, let image = UIImage(data: photo) {
                Button {
                    menuOpen.toggle()
                } label: {
                    labelled("Edit Profile Photo") {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: side, height: side)
                            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                    }
                }
            } else {
                PhotosPicker(selection: $picked, matching: .images) {
                    labelled("Add Profile Photo") {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(OL.Colors.quiet, style: StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
                            .frame(width: side, height: side)
                            .overlay { icon("icon-plus").foregroundStyle(OL.Colors.ink) }
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) {
            if menuOpen {
                menu
                    .offset(y: side + 8)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: menuOpen)
        .onChange(of: picked) { _, item in load(item) }
    }

    private func labelled(_ title: String, @ViewBuilder tile: () -> some View) -> some View {
        VStack(spacing: 12) {
            tile()
            Text(title)
                .font(OL.text(14))
                .foregroundStyle(OL.Colors.ink)
        }
        .contentShape(Rectangle())
    }

    /// The menu under a photo, in the solid pill's voice: on Classic black, with a 24pt
    /// icon and a 16pt white label.
    private var menu: some View {
        VStack(alignment: .leading, spacing: 0) {
            PhotosPicker(selection: $picked, matching: .images) {
                menuRow("icon-image", "Choose Photo")
            }
            Button {
                photo = nil
                menuOpen = false
            } label: {
                menuRow("icon-x", "Remove Photo")
            }
        }
        .buttonStyle(.plain)
        .padding(8)
        .plated(surface.solid, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .fixedSize()
    }

    private func menuRow(_ name: String, _ title: String) -> some View {
        HStack(spacing: 8) {
            icon(name)
            Text(title)
                .font(OL.text(16))
        }
        .foregroundStyle(surface.onSolid)
        .padding(.leading, 10)
        .padding(.trailing, 18)
        .frame(height: 44)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func icon(_ name: String) -> some View {
        Image(name)
            .resizable()
            .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
    }

    /// Keeps a copy no larger than 600pt on its long side, as JPEG.
    private func load(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            guard let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) else { return }
            let scale = min(1, 600 / max(image.size.width, image.size.height))
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
            await MainActor.run {
                photo = small.jpegData(compressionQuality: 0.85)
                menuOpen = false
                picked = nil
            }
        }
    }
}

/// The name, under its label: 20pt Light on a hairline.
struct NameField: View {
    @Binding var name: String

    var body: some View {
        ProfileField(label: "Name", prompt: "What should we call you?", text: $name)
            .textInputAutocapitalization(.words)
    }
}

/// The email, in the same field as the name.
struct EmailField: View {
    @Binding var email: String

    var body: some View {
        ProfileField(label: "Email", prompt: "you@example.com", text: $email)
            .textInputAutocapitalization(.never)
            .keyboardType(.emailAddress)
            .textContentType(.emailAddress)
    }
}

/// One line of the profile under its label: 20pt Light on a hairline.
private struct ProfileField: View {
    let label: String
    let prompt: String
    @Binding var text: String

    @Environment(\.surface) private var surface

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(OL.text(14))
                .foregroundStyle(OL.Colors.ink)
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(surface.placeholder))
                .font(OL.display(20))
                .foregroundStyle(surface.ink)
                .tint(OL.Colors.accent)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .padding(.bottom, 16)
                .overlay(alignment: .bottom) { Hairline() }
        }
    }
}
