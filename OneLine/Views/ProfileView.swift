import AuthenticationServices
import SwiftData
import SwiftUI

/// Opened from the profile picture on Main: photo, name, email, the Apple sign-in, and
/// two rows that open Your Data and Settings as drawers of their own.
struct ProfileView: View {
    /// A page Profile can open straight onto, from the sidebar on a wide window.
    enum Page { case data, settings }

    /// The pages that rise over Profile.
    private enum Drawer {
        case data, settings

        /// Screenshot hooks: `-openYourData`, `-openSettings`.
        static let atLaunch: Drawer? = {
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("-openYourData") { return .data }
            if arguments.contains("-openSettings") { return .settings }
            return nil
        }()
    }

    @Environment(\.modelContext) private var context
    @Environment(AppleAccount.self) private var apple
    @Environment(ToastCenter.self) private var toasts
    @Query(sort: \Day.date) private var days: [Day]
    @AppStorage(Preferences.onboarded) private var onboarded = false
    @AppStorage(Preferences.folder) private var folder = false

    @Bindable var profile: Profile
    /// Given, Profile opens on that page, and leaving the page closes Profile with it.
    var start: Page?
    let onDone: () -> Void
    @Environment(\.wide) private var wide

    @Environment(\.look) private var look
    @State private var confirmingDelete = ProcessInfo.processInfo.arguments.contains("-confirmDelete")
    /// Set the moment Delete Data is confirmed. A deleted profile must never be read again,
    /// so from then on this screen draws nothing, however long it stays up.
    @State private var deleted = false
    /// The drawer risen over Profile, if any, and whether it is up or on its way.
    @State private var drawer = Drawer.atLaunch
    @State private var drawerUp = Drawer.atLaunch != nil

    /// `SheetScaffold`'s padding at the foot.
    private static let foot: CGFloat = 40

    var body: some View {
        if deleted {
            Color.clear
        } else {
            sheet
        }
    }

    private var sheet: some View {
        ZStack {
            // Apple's glass cannot see through other glass. On the Glass theme Profile
            // steps out from under a page that has risen over it, so that page is glass too.
            SheetScaffold(title: "Profile") {
                CircleIconButton(icon: "icon-check", style: .filled, action: onDone)
            } content: {
                // One scroll, for small phones.
                GeometryReader { geo in
                    ScrollView {
                        fields
                            .padding(.bottom, Self.foot)
                            .frame(minHeight: geo.size.height)
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                }
                // The scroll runs to the bottom edge of the sheet, through the sheet's own
                // foot padding, so nothing white covers the last rows while they scroll.
                .padding(.bottom, -Self.foot)
            }
            .opacity(drawerUp && look.sheet.plate.system != nil ? 0 : 1)

            if let drawer {
                Group {
                    switch drawer {
                    case .data: YourDataView(days: days, onBack: hideDrawer, onDone: hideDrawer, onDelete: { confirmingDelete = true })
                    case .settings: SettingsView(onBack: hideDrawer, onDone: hideDrawer)
                    }
                }
                // Opened straight onto this page, there is no Profile to go back to.
                .environment(\.placeBackHidden, start != nil)
                // One drawer per page, so a page opened while another is leaving rises afresh.
                .id(drawer)
                .drawerRise(drawerUp)
                // Only a drawer that is up takes touches, never one on its way out.
                .allowsHitTesting(drawerUp)
                .transition(.identity)
                .zIndex(1)
                .onAppear {
                    withAnimation(OL.Motion.drawerIn) { drawerUp = true }
                }
            }

            // Above the drawers: Delete Data is asked for from Your Data.
            if confirmingDelete {
                DeleteDrawer(onDelete: deleteEverything, onCancel: { confirmingDelete = false })
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .sensoryFeedback(OL.Motion.pageFeel, trigger: drawerUp)
        .onAppear {
            if let start, drawer == nil {
                drawer = start == .data ? .data : .settings
                drawerUp = true
            }
        }
        .animation(.easeOut(duration: 0.2), value: confirmingDelete)
        .onChange(of: profile.name) { profile.updatedAt = .now }
        .onChange(of: profile.photo) { profile.updatedAt = .now }
        .onChange(of: profile.email) { profile.updatedAt = .now }
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 0) {
            PhotoControl(photo: $profile.photo, scale: 1.5)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
                .zIndex(1)

            NameField(name: $profile.name)
                .padding(.top, 20)

            EmailField(email: $profile.email)
                .padding(.top, 20)

            Spacer(minLength: 32)

            // The two pages Profile opens, together under one title, resting on the
            // Apple sign-in at the foot of the page.
            // On a wide window both pages are in the sidebar, so they are not repeated here.
            if wide == nil {
                Text("Settings")
                    .font(OL.text(14))
                    .foregroundStyle(OL.Colors.ink)
                row("Your Data", opens: .data)
                row("Appearance", opens: .settings)
            }

            // The Apple sign-in is the last thing on the page.
            if apple.isSignedIn {
                HStack(spacing: 16) {
                    Text("Signed in with Apple")
                        .font(OL.display(20))
                        .foregroundStyle(OL.Colors.ink)
                    Spacer()
                    PillButton(title: "Sign Out", icon: "icon-log-out") {
                        apple.signOut()
                        toasts.show("Signed Out", feel: .light)
                        // Signing out leaves the journal for the sign-in page. Nothing is
                        // deleted: the entries are there again after signing in or skipping.
                        onDone()
                        withAnimation(.easeOut(duration: 0.3)) { onboarded = false }
                    }
                }
                .padding(.top, 16)
            } else {
                AppleButton(onSignIn: signedIn)
                    .padding(.top, 16)
            }
        }
    }

    /// A row that opens one of Profile's drawers.
    private func row(_ title: String, opens page: Drawer) -> some View {
        Button {
            drawerUp = false
            drawer = page
        } label: {
            HStack {
                Text(title)
                    .font(OL.display(20))
                Spacer()
                Image("icon-chevron-right")
                    .resizable()
                    .frame(width: OL.Metrics.iconSize, height: OL.Metrics.iconSize)
            }
            .foregroundStyle(OL.Colors.ink)
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) { Hairline() }
    }

    private func hideDrawer() {
        // Opened straight onto a page: leaving the page leaves Profile.
        if start != nil { onDone(); return }
        withAnimation(OL.Motion.drawerOut) { drawerUp = false }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(OL.Motion.drawerOutSeconds))
            // A drawer opened in the meantime stays.
            if !drawerUp { drawer = nil }
        }
    }

    /// Apple shares the name only on a first sign-in; name and email fill their fields when empty.
    private func signedIn(_ authorization: ASAuthorization) {
        let shared = apple.signIn(with: authorization)
        if let name = shared.name, profile.trimmedName.isEmpty { profile.name = name }
        if let email = shared.email, profile.trimmedEmail.isEmpty { profile.email = email }
        AppleDiagnostics.record("signedIn", ["from": "profile", "aProfileHasName": OnboardingFlow.aProfileHasName(in: context)])
        toasts.show("Signed In")
    }

    /// Removes every entry, the profile and the copy in Files, forgets the sign-in, and
    /// returns the app to first launch.
    private func deleteEverything() {
        let context = context
        deleted = true
        for day in days { context.delete(day) }
        folder = false
        EntriesCopy.removeFile()
        apple.signOut()
        confirmingDelete = false
        withAnimation(.easeOut(duration: 0.3)) { onboarded = false }   // first launch replaces Main, and this screen with it
        toasts.show("Data Deleted", feel: .none)   // the hold already gave its own tap

        // The profile goes last, once nothing on screen is still reading it.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            for profile in (try? context.fetch(FetchDescriptor<Profile>())) ?? [] {
                context.delete(profile)
            }
            try? context.save()
        }
    }
}

/// The confirmation that rises from the foot before anything is deleted. Nothing is
/// removed by a tap: the red button has to be held. The words default to deleting all data.
struct DeleteDrawer: View {
    var title = "Delete all data forever?"
    var detail = "Gone from this \(OL.deviceName) and iCloud. This can’t be undone."
    var hold = "Hold to Delete"
    let onDelete: () -> Void
    let onCancel: () -> Void

    @Environment(\.look) private var look

    var body: some View {
        ZStack(alignment: .bottom) {
            Glass(tint: Color.black.opacity(0.25), blur: 24, shape: Rectangle())
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)

            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(OL.display(20))
                    .foregroundStyle(OL.Colors.destructive)
                Text(detail)
                    .font(OL.text(14))
                    .padding(.top, 8)
                HoldCapsuleButton(title: hold, fill: OL.Colors.danger, action: onDelete)
                    .padding(.top, 24)
                CapsuleButton(title: "Cancel", action: onCancel)
                    .padding(.top, 8)
            }
            .foregroundStyle(OL.Colors.ink)
            .padding(.horizontal, OL.Metrics.cardPadding)
            .padding(.top, OL.Metrics.cardPadding)
            .padding(.bottom, 24)
            .onSurface(look.sheet)
            .plated(look.sheet.plate, in: RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
            .padding(OL.Metrics.homePadding)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(.container, edges: .bottom)
    }
}
