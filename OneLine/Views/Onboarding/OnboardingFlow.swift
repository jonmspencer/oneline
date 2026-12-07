import AuthenticationServices
import SwiftData
import SwiftUI

/// First launch: sign in with Apple or skip, then (only after skipping) name and photo,
/// then where entries are kept. Ends on Main.
struct OnboardingFlow: View {
    enum Step: String { case signIn, name, data }

    @Environment(\.modelContext) private var context
    @Environment(AppleAccount.self) private var apple

    let onFinish: () -> Void

    @State private var step = Step(rawValue: Preferences.launchValue(after: "-onboardingStep") ?? "") ?? .signIn
    @State private var name = ""
    @State private var photo: Data?
    @Environment(\.wide) private var wide

    var body: some View {
        ZStack {
            // The first page has a background of its own; the steps after it show the chosen one.
            AtmosphereBackground(showing: step == .signIn ? Backgrounds.signIn : nil)

            switch step {
            case .signIn:
                // Someone coming back after signing out has done the other steps already.
                SignInView(onApple: signedIn, onSkip: { if returning { onFinish() } else { go(to: .name) } })
                    .transition(.opacity)
            case .name:
                SheetScaffold(title: "Glad you’re here") {
                    EmptyView()
                } content: {
                    VStack(spacing: 24) {
                        PhotoControl(photo: $photo)
                            .zIndex(1)
                        NameField(name: $name)
                    }
                    .padding(.top, 24)
                    Spacer(minLength: 24)
                    CapsuleButton(title: "Continue") {
                        saveProfile()
                        go(to: .data)
                    }
                }
                .modifier(WidePanel(on: wide != nil))
                .transition(wide != nil ? .opacity : .move(edge: .bottom))
            case .data:
                SheetScaffold(title: "Where your entries are kept") {
                    EmptyView()
                } content: {
                    Text("Your Data")
                        .font(OL.text(14))
                        .foregroundStyle(OL.Colors.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 24)
                        .padding(.bottom, 4)
                    DataRows()
                    Spacer(minLength: 24)
                    CapsuleButton(title: "Continue", action: onFinish)
                }
                .modifier(WidePanel(on: wide != nil))
                .transition(wide != nil ? .opacity : .move(edge: .bottom))
            }
        }
        .sensoryFeedback(OL.Motion.pageFeel, trigger: step)
    }

    private func go(to next: Step) {
        withAnimation(OL.Motion.drawerIn) { step = next }
    }

    /// Signing in with Apple never asks for a name: the one Apple shared is used, and
    /// without one the name is left for Profile. As in Profile, the name and email only
    /// fill what is empty, and the photo is never touched: after a reinstall the profile
    /// that iCloud restored may already hold all three.
    private func signedIn(_ authorization: ASAuthorization) {
        let shared = apple.signIn(with: authorization)
        if shared.name != nil || shared.email != nil {
            let profile = Profile.current(in: context)
            if let sharedName = shared.name, profile.trimmedName.isEmpty { profile.name = sharedName }
            if let sharedEmail = shared.email, profile.trimmedEmail.isEmpty { profile.email = sharedEmail }
            profile.updatedAt = .now
        }
        AppleDiagnostics.record("signedIn", ["from": "first launch", "aProfileHasName": Self.aProfileHasName(in: context)])
        if returning { onFinish() } else { go(to: .data) }
    }

    /// This journal has been set up before: it has a named profile or an entry. Looks
    /// without creating anything.
    private var returning: Bool {
        Self.aProfileHasName(in: context) || ((try? context.fetchCount(FetchDescriptor<Day>())) ?? 0) > 0
    }

    /// For the debug record only: looks without creating a profile.
    static func aProfileHasName(in context: ModelContext) -> Bool {
        ((try? context.fetch(FetchDescriptor<Profile>())) ?? []).contains { !$0.trimmedName.isEmpty }
    }

    private func saveProfile() {
        let profile = Profile.current(in: context)
        // On a second device the profile may already have come from iCloud. Only what was
        // given here is written, so skipping the name or the photo never wipes one kept there.
        let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !typed.isEmpty || profile.trimmedName.isEmpty { profile.name = typed }
        if let photo { profile.photo = photo }
        profile.updatedAt = .now
    }
}

/// On a wide window a first-launch sheet is a panel in the middle of it, the size the
/// Profile panel is there, rather than a sheet stretched from edge to edge.
private struct WidePanel: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        if on {
            content
                // As large as 480 by 640, and smaller when the window is.
                .frame(maxWidth: 480, maxHeight: 640)
                .clipShape(RoundedRectangle(cornerRadius: OL.Metrics.surfaceRadius, style: .continuous))
                .padding(24)
        } else {
            content
        }
    }
}

/// Over the atmosphere: the headline, what the app is for, and the two ways in.
struct SignInView: View {
    let onApple: (ASAuthorization) -> Void
    let onSkip: () -> Void
    /// On a wide window everything sits in one narrow column in the middle, centred.
    @Environment(\.wide) private var wide

    var body: some View {
        VStack(alignment: wide != nil ? .center : .leading, spacing: 0) {
            VStack(alignment: wide != nil ? .center : .leading, spacing: 16) {
                Text("Today never\nhappens again.")
                    .font(OL.display(32))
                    .lineSpacing(0)
                Text("So much of our lives are lost because so much is forgotten. Write just one line about today to hang on to it.")
                    .font(OL.display(20))
                    .lineSpacing(6)
                    .frame(maxWidth: 300, alignment: wide != nil ? .center : .leading)
            }
            .multilineTextAlignment(wide != nil ? .center : .leading)
            .foregroundStyle(OL.Colors.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, wide != nil ? 0 : 39)

            if wide != nil {
                Color.clear.frame(height: 40)
            } else {
                Spacer(minLength: 24)
            }

            VStack(spacing: 8) {
                AppleButton(onSignIn: onApple)
                CapsuleButton(title: "Skip for now", action: onSkip)
            }
            .padding(.bottom, wide != nil ? 0 : 40)
        }
        .padding(.horizontal, OL.Metrics.homePadding)
        // Wide: the buttons are the column's width, not the window's.
        .frame(maxWidth: wide != nil ? 300 + 2 * OL.Metrics.homePadding : .infinity)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: wide != nil ? .center : .topLeading)
        .ignoresSafeArea(.container, edges: .bottom)
    }
}

/// "Sign in with Apple" as one of our own 48pt capsules: Apple's logo, our 16pt type.
/// Apple permits a custom button that keeps its logo, an approved title, and black or
/// white only: white on a dark surface (the background on Classic), black on a light one
/// (the white sheet). The name and email are requested.
struct AppleButton: View {
    let onSignIn: (ASAuthorization) -> Void

    @Environment(\.surface) private var surface
    @State private var request = AppleSignInRequest()

    private var white: Bool { surface.isDark }

    var body: some View {
        Button {
            request.start(onSignIn)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "apple.logo")
                    .font(.system(size: 16, weight: .medium))
                Text("Sign in with Apple")
                    .font(OL.text(16))
            }
            .foregroundStyle(white ? Color.black : Color.white)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(white ? Color.white : Color.black, in: Capsule())
        }
        .buttonStyle(PressScaleStyle())
    }
}

/// Runs one Sign in with Apple request and hands back the result.
final class AppleSignInRequest: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private var completion: ((ASAuthorization) -> Void)?

    func start(_ completion: @escaping (ASAuthorization) -> Void) {
        // One request at a time: a second tap would fail at once and take the first one's
        // result, and Apple's one-time name, down with it.
        guard self.completion == nil else { return }
        self.completion = completion
        AppleDiagnostics.record("requestStarted")
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        controller.performRequests()
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        completion?(authorization)
        completion = nil
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        AppleDiagnostics.record("signInError", ["domain": (error as NSError).domain, "code": (error as NSError).code])
        completion = nil   // cancelled or failed: stay where we are
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first ?? ASPresentationAnchor()
    }
}

/// The three places entries are kept, as switches. Used on first launch and in Profile.
struct DataRows: View {
    var compact = false

    @AppStorage(Preferences.iCloud) private var iCloud = true
    @AppStorage(Preferences.folder) private var folder = false
    @Query private var photos: [DayPhoto]

    /// "128 photos · 96 MB", once there is a photo to count.
    private var photoUsage: String? {
        guard !photos.isEmpty else { return nil }
        let size = ByteCountFormatter.string(fromByteCount: Int64(photos.reduce(0) { $0 + $1.bytes }), countStyle: .file)
        return "\(photos.count == 1 ? "1 photo" : "\(photos.count) photos") · \(size)"
    }

    var body: some View {
        VStack(spacing: 0) {
            ToggleRow(title: "On this \(OL.deviceName)", compact: compact, locked: true, isOn: .constant(true))
            ToggleRow(title: "In your iCloud", detail: photoUsage, compact: compact, isOn: $iCloud)
            // On is all it takes: `FolderCopyWatcher` writes the file and keeps it current.
            ToggleRow(title: "As a file you can open", detail: "A folder in \(OL.filesName), always up to date.", compact: compact, isOn: $folder)
        }
    }
}
