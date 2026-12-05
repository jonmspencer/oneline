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

    var body: some View {
        ZStack {
            AtmosphereBackground()

            switch step {
            case .signIn:
                SignInView(onApple: signedIn, onSkip: { go(to: .name) })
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
                .transition(.move(edge: .bottom))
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
                .transition(.move(edge: .bottom))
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
        go(to: .data)
    }

    /// For the debug record only: looks without creating a profile.
    static func aProfileHasName(in context: ModelContext) -> Bool {
        ((try? context.fetch(FetchDescriptor<Profile>())) ?? []).contains { !$0.trimmedName.isEmpty }
    }

    private func saveProfile() {
        let profile = Profile.current(in: context)
        profile.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        profile.photo = photo
        profile.updatedAt = .now
    }
}

/// Over the atmosphere: the headline, what the app is for, and the two ways in.
struct SignInView: View {
    let onApple: (ASAuthorization) -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Today never\nhappens again.")
                    .font(OL.display(32))
                    .lineSpacing(0)
                Text("So much of our lives are lost because so much is forgotten. Write just one line about today to hang on to it.")
                    .font(OL.display(20))
                    .lineSpacing(6)
                    .frame(maxWidth: 300, alignment: .leading)
            }
            .foregroundStyle(OL.Colors.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 39)

            Spacer(minLength: 24)

            VStack(spacing: 8) {
                AppleButton(onSignIn: onApple)
                CapsuleButton(title: "Skip for now", action: onSkip)
            }
            .padding(.bottom, 40)
        }
        .padding(.horizontal, OL.Metrics.homePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
            ToggleRow(title: "On this iPhone", compact: compact, locked: true, isOn: .constant(true))
            ToggleRow(title: "In your iCloud", detail: photoUsage, compact: compact, isOn: $iCloud)
            // On is all it takes: `FolderCopyWatcher` writes the file and keeps it current.
            ToggleRow(title: "As a file you can open", detail: "A folder in Files, always up to date.", compact: compact, isOn: $folder)
        }
    }
}
