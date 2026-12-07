import SwiftUI

/// Your Data, opened from Profile: where entries are kept, and the two data links
/// (Download, Delete Data).
struct YourDataView: View {
    /// Every day, for Download. Handed in by Profile, which stops drawing the moment
    /// Delete Data is confirmed, so a deleted day is never read here.
    let days: [Day]
    let onBack: () -> Void
    let onDone: () -> Void
    /// Asks for the confirmation; nothing is deleted by this tap.
    let onDelete: () -> Void

    var body: some View {
        SheetScaffold(title: "Your Data") {
            BackButton(action: onBack)
        } trailing: {
            CircleIconButton(icon: "icon-check", style: .filled, action: onDone)
        } content: {
            DataRows()
                .padding(.top, 8)

            Spacer(minLength: 16)

            Hairline()
            HStack {
                ShareLink(item: EntriesFile(markdown: EntriesCopy.markdown(for: days)), preview: SharePreview(EntriesCopy.fileName)) {
                    LinkLabel(title: "Download")
                }
                // On a Mac a share link would otherwise draw as a grey push button.
                .buttonStyle(.plain)
                Spacer()
                Button(action: onDelete) {
                    LinkLabel(title: "Delete Data", color: OL.Colors.destructive)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
