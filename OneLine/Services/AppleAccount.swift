import AuthenticationServices
import Foundation
import Observation
import Security

/// Sign in with Apple, used only to learn the person's name and email. The Apple user ID is
/// kept in the Keychain on this device; nothing is sent anywhere.
@Observable
final class AppleAccount {
    private(set) var userID: String?

    var isSignedIn: Bool { userID != nil }

    init() {
        // Launch hook: `-signOut` forgets the sign-in on this device before anything reads it.
        if ProcessInfo.processInfo.arguments.contains("-signOut") { Keychain.delete(Self.account) }
        if ProcessInfo.processInfo.arguments.contains("-fakeSignedIn") {
            userID = "debug"   // screenshot hook: never written to the Keychain
        } else {
            userID = Keychain.read(Self.account)
        }
    }

    /// What Apple shared about the person. Either can be missing.
    struct Shared {
        var name: String?
        var email: String?
    }

    /// Stores the sign-in and returns the name and email Apple shared. Apple only shares
    /// the name the first time a person signs in, so the caller must save it.
    func signIn(with authorization: ASAuthorization) -> Shared {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            AppleDiagnostics.record("signIn", ["credential": "not an Apple ID credential"])
            return Shared()
        }
        let previousUser = userID
        userID = credential.user
        let userStatus = Keychain.write(credential.user, for: Self.account)

        // Kept in the Keychain, which outlives a reinstall, because Apple will not share it again.
        let fromApple = Self.name(from: credential.fullName)
        let nameStatus = fromApple.map { Keychain.write($0, for: Self.sharedName) }
        let kept = fromApple == nil ? Keychain.read(Self.sharedName) : nil

        // The email comes with a first sign-in, and after that inside Apple's signed token.
        let emailFromApple = Self.clean(credential.email) ?? Self.clean(Self.tokenEmail(credential.identityToken))
        if let emailFromApple { Keychain.write(emailFromApple, for: Self.sharedEmail) }
        let email = emailFromApple ?? Keychain.read(Self.sharedEmail)
        AppleDiagnostics.record("signIn", [
            "appleSentName": fromApple != nil,
            "fullNameIsNil": credential.fullName == nil,
            "givenNamePresent": !(credential.fullName?.givenName ?? "").isEmpty,
            "familyNamePresent": !(credential.fullName?.familyName ?? "").isEmpty,
            "emailPresent": credential.email != nil,
            "emailSource": Self.clean(credential.email) != nil ? "apple" : (emailFromApple != nil ? "token" : (email != nil ? "keychain" : "none")),
            "authorizedScopes": credential.authorizedScopes.map(\.rawValue),
            "realUserStatus": credential.realUserStatus.rawValue,
            "hadStoredUser": previousUser != nil,
            "sameUserAsStored": previousUser.map { $0 == credential.user },
            "nameSource": fromApple != nil ? "apple" : (kept != nil ? "keychain" : "none"),
            "keychainUserWriteStatus": userStatus,
            "keychainNameWriteStatus": nameStatus,
        ])
        return Shared(name: fromApple ?? kept, email: email)
    }

    private static func clean(_ text: String?) -> String? {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    /// The `email` claim in Apple's identity token (a JWT: three base64url parts).
    private static func tokenEmail(_ token: Data?) -> String? {
        guard let token, let text = String(data: token, encoding: .utf8) else { return nil }
        let parts = text.split(separator: ".")
        guard parts.count == 3 else { return nil }
        var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload),
              let claims = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return claims["email"] as? String
    }

    private static func name(from components: PersonNameComponents?) -> String? {
        guard let components else { return nil }
        let given = components.givenName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !given.isEmpty { return given }
        let full = PersonNameComponentsFormatter().string(from: components).trimmingCharacters(in: .whitespacesAndNewlines)
        return full.isEmpty ? nil : full
    }

    func signOut() {
        AppleDiagnostics.record("signOut", ["hadStoredUser": userID != nil])
        userID = nil
        Keychain.delete(Self.account)
    }

    /// Signs out here if the person has revoked the sign-in in their Apple ID settings.
    func refresh() async {
        #if targetEnvironment(simulator)
        AppleDiagnostics.record("launch", [
            "storedUser": userID != nil, "storedName": Keychain.read(Self.sharedName) != nil,
            "credentialState": "not checked on simulator",
        ])
        #else
        guard let userID, userID != "debug" else {
            AppleDiagnostics.record("launch", ["storedUser": false, "storedName": Keychain.read(Self.sharedName) != nil])
            return
        }
        let state = try? await ASAuthorizationAppleIDProvider().credentialState(forUserID: userID)
        AppleDiagnostics.record("launch", [
            "storedUser": true, "storedName": Keychain.read(Self.sharedName) != nil,
            "credentialState": AppleDiagnostics.describe(state),
        ])
        if state == .revoked || state == .notFound {
            await MainActor.run { signOut() }
        }
        #endif
    }

    private static let account = "appleUserID"
    private static let sharedName = "appleSharedName"
    private static let sharedEmail = "appleSharedEmail"
}

private enum Keychain {
    private static let service = Bundle.main.bundleIdentifier ?? "oneline"

    private static func query(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    static func read(_ account: String) -> String? {
        var query = query(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func write(_ value: String, for account: String) -> OSStatus {
        delete(account)
        var query = query(account)
        query[kSecValueData as String] = Data(value.utf8)
        return SecItemAdd(query as CFDictionary, nil)
    }

    static func delete(_ account: String) {
        SecItemDelete(query(account) as CFDictionary)
    }
}

/// Debug builds only: a local record of what Apple returned on each sign-in and of the
/// stored sign-in at each launch, so a missing name can be traced. It never holds a name
/// or an ID, only whether each was present. One JSON object per line, in the app's Caches
/// folder (`apple-signin-diagnostics.jsonl`). Release builds record nothing.
enum AppleDiagnostics {
    static func record(_ event: String, _ fields: @autoclosure () -> [String: Any?] = [:]) {
        #if DEBUG
        var line: [String: Any] = fields().mapValues { $0 ?? NSNull() }
        line["event"] = event
        line["at"] = ISO8601DateFormatter().string(from: Date())
        guard var data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) else { return }
        data.append(Data("\n".utf8))
        let url = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("apple-signin-diagnostics.jsonl")
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            try? data.write(to: url, options: .atomic)
        }
        #endif
    }

    static func describe(_ state: ASAuthorizationAppleIDProvider.CredentialState?) -> String {
        switch state {
        case .authorized: "authorized"
        case .revoked: "revoked"
        case .notFound: "notFound"
        case .transferred: "transferred"
        case nil: "could not be checked"
        @unknown default: "unknown"
        }
    }
}
