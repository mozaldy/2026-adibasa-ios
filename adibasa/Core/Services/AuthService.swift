import Foundation
import FirebaseAuth

@Observable
final class AuthService {
    private(set) var currentUser: User?
    private var listenerHandle: AuthStateDidChangeListenerHandle?

    init() {
        self.currentUser = Auth.auth().currentUser
        self.listenerHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                self?.currentUser = user
            }
        }
    }

    deinit {
        if let handle = listenerHandle {
            Auth.auth().removeStateDidChangeListener(handle)
        }
    }

    var uid: String? { currentUser?.uid }
    var isSignedIn: Bool { currentUser != nil }
    var email: String? { currentUser?.email }
    var displayName: String? { currentUser?.displayName }

    @discardableResult
    func signUp(email: String, password: String, displayName: String) async throws -> User {
        let result = try await Auth.auth().createUser(withEmail: email, password: password)
        let change = result.user.createProfileChangeRequest()
        change.displayName = displayName
        try await change.commitChanges()
        currentUser = Auth.auth().currentUser
        return result.user
    }

    @discardableResult
    func signIn(email: String, password: String) async throws -> User {
        let result = try await Auth.auth().signIn(withEmail: email, password: password)
        currentUser = result.user
        return result.user
    }

    func sendPasswordReset(email: String) async throws {
        try await Auth.auth().sendPasswordReset(withEmail: email)
    }

    func signOut() throws {
        try Auth.auth().signOut()
        currentUser = nil
    }

    @discardableResult
    func signInWithApple(idTokenString: String, nonce: String, fullName: String?) async throws -> User {
        let credential = OAuthProvider.appleCredential(
            withIDToken: idTokenString,
            rawNonce: nonce,
            fullName: nil
        )
        let result = try await Auth.auth().signIn(with: credential)
        if let fullName, !fullName.isEmpty, (result.user.displayName ?? "").isEmpty {
            let change = result.user.createProfileChangeRequest()
            change.displayName = fullName
            try await change.commitChanges()
        }
        currentUser = Auth.auth().currentUser ?? result.user
        return result.user
    }

    func updateDisplayName(_ name: String) async throws {
        guard let user = currentUser else { return }
        let change = user.createProfileChangeRequest()
        change.displayName = name
        try await change.commitChanges()
        currentUser = Auth.auth().currentUser
    }

    func deleteAccount() async throws {
        guard let user = currentUser else { return }
        try await user.delete()
        currentUser = nil
    }
}
