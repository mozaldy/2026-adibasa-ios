import AuthenticationServices
import CryptoKit
import Security
import SwiftUI

struct AccountAuthSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var isSignUpMode = false
    @State private var displayName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var infoMessage: String?
    @State private var currentNonce: String?

    var body: some View {
        NavigationStack {
            ZStack {
                AdibasaTheme.surfaceCream.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 18) {
                        VStack(spacing: 8) {
                            Image("Branding/logo")
                                .resizable()
                                .scaledToFit()
                                .frame(height: 60)

                            Text(isSignUpMode ? "Buat Akun Adibasa" : "Masuk ke Adibasa")
                                .font(AdibasaTheme.heading)
                                .foregroundStyle(AdibasaTheme.brandBrown)

                            Text("Simpan progres belajar agar bisa dilanjutkan di perangkat lain.")
                                .font(.subheadline)
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 8)

                        // Native Sign in with Apple
                        SignInWithAppleButton(.continue) { request in
                            let nonce = Self.randomNonceString()
                            currentNonce = nonce
                            request.requestedScopes = [.fullName, .email]
                            request.nonce = Self.sha256(nonce)
                        } onCompletion: { result in
                            handleAppleSignIn(result)
                        }
                        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                        .frame(height: 50)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        HStack {
                            Rectangle().fill(AdibasaTheme.outlineTan.opacity(0.4)).frame(height: 1)
                            Text("atau dengan email")
                                .font(.caption)
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                            Rectangle().fill(AdibasaTheme.outlineTan.opacity(0.4)).frame(height: 1)
                        }

                        AdibasaCard(padding: 16) {
                            VStack(alignment: .leading, spacing: 12) {
                                if isSignUpMode {
                                    Text("Nama panggilan (opsional)").font(.subheadline.bold())
                                    TextField("Nama panggilan", text: $displayName)
                                        .textContentType(.name)
                                        .padding(12)
                                        .background(RoundedRectangle(cornerRadius: 12).fill(AdibasaTheme.surfaceCream.opacity(0.7)))
                                }

                                Text("Email").font(.subheadline.bold())
                                TextField("Email", text: $email)
                                    .textContentType(.emailAddress)
                                    .keyboardType(.emailAddress)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .padding(12)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(AdibasaTheme.surfaceCream.opacity(0.7)))

                                Text("Kata sandi").font(.subheadline.bold())
                                SecureField("Kata sandi", text: $password)
                                    .textContentType(isSignUpMode ? .newPassword : .password)
                                    .padding(12)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(AdibasaTheme.surfaceCream.opacity(0.7)))

                                if isSignUpMode {
                                    Text("Gunakan minimal 6 karakter.").font(.subheadline)
                                }

                                if let errorMessage {
                                    Text(errorMessage)
                                        .font(.caption)
                                        .foregroundStyle(AdibasaTheme.destructiveText)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }

                                if let infoMessage {
                                    Text(infoMessage)
                                        .font(.caption)
                                        .foregroundStyle(AdibasaTheme.successText)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }

                                Button {
                                    Task { await submitEmailAuth() }
                                } label: {
                                    if isLoading {
                                        ProgressView().tint(AdibasaTheme.onAction)
                                    } else {
                                        Text(isSignUpMode ? "Daftar" : "Masuk")
                                    }
                                }
                                .buttonStyle(AdibasaPrimaryButtonStyle())
                                .disabled(isLoading || email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.isEmpty || (isSignUpMode && password.count < 6))
                            }
                        }

                        VStack(spacing: 16) {
                            Button(isSignUpMode ? "Sudah punya akun? Masuk" : "Belum punya akun? Daftar") {
                                isSignUpMode.toggle()
                                errorMessage = nil
                                infoMessage = nil
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AdibasaTheme.brandGreenDark)

                            if !isSignUpMode {
                                Button("Lupa sandi?") {
                                    Task { await sendReset() }
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AdibasaTheme.secondaryInk)
                            }
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Akun Adibasa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Tutup") { dismiss() }
                        .foregroundStyle(AdibasaTheme.brandBrown)
                }
            }
        }
    }

    private func submitEmailAuth() async {
        isLoading = true
        errorMessage = nil
        infoMessage = nil
        defer { isLoading = false }

        do {
            if isSignUpMode {
                let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
                try await appState.authService.signUp(
                    email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                    password: password,
                    displayName: name.isEmpty ? appState.currentUser.displayName : name
                )
            } else {
                try await appState.authService.signIn(
                    email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                    password: password
                )
            }
            await appState.syncSignedInUser()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func sendReset() async {
        errorMessage = nil
        infoMessage = nil
        guard !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Masukkan email untuk menerima tautan pengaturan ulang kata sandi."
            return
        }
        do {
            try await appState.authService.sendPasswordReset(email: email.trimmingCharacters(in: .whitespacesAndNewlines))
            infoMessage = "Link reset kata sandi dikirim ke emailmu."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func handleAppleSignIn(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code == .canceled { return }
            errorMessage = "Belum bisa masuk dengan Apple. Silakan coba lagi."
        case .success(let auth):
            guard let credential = auth.credential as? ASAuthorizationAppleIDCredential,
                  let nonce = currentNonce,
                  let tokenData = credential.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8) else {
                errorMessage = "Gagal memproses kredensial Apple ID."
                return
            }

            let fullName = [credential.fullName?.givenName, credential.fullName?.familyName]
                .compactMap { $0 }
                .joined(separator: " ")

            Task {
                isLoading = true
                defer { isLoading = false }
                do {
                    try await appState.authService.signInWithApple(
                        idTokenString: idToken,
                        nonce: nonce,
                        fullName: fullName.isEmpty ? nil : fullName
                    )
                    await appState.syncSignedInUser()
                    dismiss()
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private static func randomNonceString(length: Int = 32) -> String {
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var result = ""
        var remaining = length
        while remaining > 0 {
            var randoms = [UInt8](repeating: 0, count: 16)
            let status = SecRandomCopyBytes(kSecRandomDefault, randoms.count, &randoms)
            guard status == errSecSuccess else { break }
            for byte in randoms where remaining > 0 {
                if byte < charset.count {
                    result.append(charset[Int(byte)])
                    remaining -= 1
                }
            }
        }
        return result
    }

    private static func sha256(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
