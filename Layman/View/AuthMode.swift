//
//  AuthMode.swift
//  Layman
//
//  Created by Abhinav Kumar on 23/04/26.
//

import Foundation
import SwiftUI
import Combine
// MARK: - Auth Mode
enum AuthMode: Hashable, CaseIterable {
    case login, signUp
}

// MARK: - Auth View Model
@MainActor
class AuthViewModel: ObservableObject {
    @Published var email = ""
    @Published var password = ""
    @Published var fullName = ""
    @Published var mode: AuthMode = .login
    @Published var isPasswordVisible = false
    @Published var isLoading = false
    @Published var errorMessage: String? = nil
    @Published var isAuthenticated = false

    // Validation
    var isEmailValid: Bool {
        email.contains("@") && email.contains(".")
    }
    var isPasswordValid: Bool {
        password.count >= 8
    }
    var canSubmit: Bool {
        if mode == .login {
            return isEmailValid && !password.isEmpty
        } else {
            return !fullName.isEmpty && isEmailValid && isPasswordValid
        }
    }
    var emailHasError: Bool {
        errorMessage != nil && errorMessage?.lowercased().contains("email") == true
    }

    func switchMode() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            mode = mode == .login ? .signUp : .login
            errorMessage = nil
            password = ""
        }
    }

    func submit() {
        guard canSubmit else { return }
        errorMessage = nil
        isLoading = true

        Task {
            do {
                if mode == .login {
                    try await SupabaseManager.shared.signIn(email: email, password: password)
                } else {
                    try await SupabaseManager.shared.signUp(email: email, password: password, fullName: fullName)
                }
                isAuthenticated = true
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoading = false
        }
    }

    func signInWithGoogle() {
        // Implement Google OAuth via Supabase
        // SupabaseManager.shared.signInWithGoogle()
    }

    func signInWithApple() {
        // Implement Apple Sign In via Supabase
        // SupabaseManager.shared.signInWithApple()
    }
}

// MARK: - Auth View
struct AuthView: View {
    @StateObject private var vm = AuthViewModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // MARK: Gradient Header
                AuthHeader(mode: vm.mode)

                // MARK: Form Card
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        AuthFormCard(vm: vm)
                            .padding(.horizontal, 20)
                            .padding(.top, 24)
                            .padding(.bottom, 40)
                    }
                }
            }
        }
        .navigationBarHidden(true)
        .ignoresSafeArea(edges: .top)
        .onTapGesture { hideKeyboard() }
        .onChange(of: vm.isAuthenticated) { _, isAuthenticated in
            if isAuthenticated {
                dismiss()
            }
        }
    }
}

// MARK: - Auth Header
struct AuthHeader: View {
    let mode: AuthMode

    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: AppColors.primary, location: 0.0),
                    .init(color: AppColors.secondary, location: 0.5),
                    .init(color: AppColors.accent, location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Decorative circle
            Circle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 200, height: 200)
                .offset(x: 80, y: -70)

            VStack(spacing: 4) {
                Spacer()
                Text("Layman")
                    .font(.custom("Georgia-Bold", size: 28))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.08), radius: 4)

                Text(mode == .login ? "Welcome back" : "Create your account")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(.white.opacity(0.78))
                    .animation(.easeInOut(duration: 0.2), value: mode)

                Spacer().frame(height: 20)
            }
        }
        .frame(height: 130)
    }
}

// MARK: - Auth Form Card
struct AuthFormCard: View {
    @ObservedObject var vm: AuthViewModel

    var body: some View {
        VStack(spacing: 0) {

            // MARK: Tab Switcher
            AuthTabSwitcher(mode: vm.mode) {
                vm.switchMode()
            }
            .padding(.bottom, 22)

            // MARK: Error Banner
            if let error = vm.errorMessage {
                ErrorBanner(message: error)
                    .padding(.bottom, 14)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            // MARK: Fields
            if vm.mode == .signUp {
                AuthField(
                    label: "Full Name",
                    placeholder: "Alex Johnson",
                    text: $vm.fullName,
                    icon: "person",
                    hasError: false
                )
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            AuthField(
                label: "Email",
                placeholder: "you@example.com",
                text: $vm.email,
                icon: "envelope",
                keyboardType: .emailAddress,
                hasError: vm.emailHasError
            )

            AuthPasswordField(
                password: $vm.password,
                isVisible: $vm.isPasswordVisible,
                placeholder: vm.mode == .login ? "Your password" : "Min. 8 characters"
            )

            if vm.mode == .login {
                HStack {
                    Spacer()
                    Button("Forgot password?") {
                        // Handle forgot password
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(AppColors.primary)
                }
                .padding(.top, -6)
                .padding(.bottom, 20)
            } else {
                Spacer().frame(height: 20)
            }

            // MARK: Submit Button
            AuthSubmitButton(
                title: vm.mode == .login ? "Log in" : "Create account",
                isLoading: vm.isLoading,
                isEnabled: vm.canSubmit
            ) {
                vm.submit()
            }
            .padding(.bottom, 20)

            // MARK: Divider
            DividerRow(text: "or continue with")
                .padding(.bottom, 16)

            // MARK: Social Buttons
            HStack(spacing: 12) {
                SocialButton(label: "Google", icon: "google") {
                    vm.signInWithGoogle()
                }
                SocialButton(label: "Apple", icon: "apple.logo") {
                    vm.signInWithApple()
                }
            }
            .padding(.bottom, 28)

            // MARK: Switch Mode
            Button {
                vm.switchMode()
            } label: {
                Group {
                    if vm.mode == .login {
                        Text("Don't have an account? ")
                            .foregroundColor(AppColors.textSecondary)
                        + Text("Sign up")
                            .foregroundColor(AppColors.primary)
                            .fontWeight(.semibold)
                    } else {
                        Text("Already have an account? ")
                            .foregroundColor(AppColors.textSecondary)
                        + Text("Log in")
                            .foregroundColor(AppColors.primary)
                            .fontWeight(.semibold)
                    }
                }
                .font(.system(size: 13))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: vm.mode)
        .animation(.easeInOut(duration: 0.25), value: vm.errorMessage)
    }
}

// MARK: - Auth Tab Switcher
struct AuthTabSwitcher: View {
    let mode: AuthMode
    let onSwitch: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach([AuthMode.login, AuthMode.signUp], id: \.self) { tab in
                Button {
                    if tab != mode { onSwitch() }
                } label: {
                    Text(tab == .login ? "Log in" : "Sign up")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(tab == mode ? AppColors.primary : AppColors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            tab == mode
                                ? Color.white
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .shadow(color: .black.opacity(0.06), radius: 4, y: 1)
                                : nil
                        )
                }
            }
        }
        .padding(3)
        .background(AppColors.background)
        .clipShape(RoundedRectangle(cornerRadius: 13))
    }
}

// MARK: - Error Banner
struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(AppColors.primary)
                .frame(width: 6, height: 6)
            Text(message)
                .font(.system(size: 12))
                .foregroundColor(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppColors.background)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(AppColors.accent.opacity(0.35), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

// MARK: - Auth Text Field
struct AuthField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    let icon: String
    var keyboardType: UIKeyboardType = .default
    var hasError: Bool = false

    @FocusState private var isFocused: Bool

    var borderColor: Color {
        if hasError { return AppColors.accent.opacity(0.5) }
        if isFocused { return AppColors.accent }
        return AppColors.secondary.opacity(0.25)
    }

    var iconColor: Color {
        if hasError { return AppColors.primary }
        if isFocused { return AppColors.accent }
        return AppColors.textSecondary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(AppColors.textSecondary)
                .tracking(0.5)

            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundColor(iconColor)
                    .frame(width: 16)

                TextField(placeholder, text: $text)
                    .font(.system(size: 14))
                    .foregroundColor(hasError ? AppColors.primary : AppColors.textPrimary)
                    .keyboardType(keyboardType)
                    .autocapitalization(keyboardType == .emailAddress ? .none : .words)
                    .autocorrectionDisabled()
                    .focused($isFocused)

                if hasError {
                    Image(systemName: "exclamationmark.circle")
                        .font(.system(size: 14))
                        .foregroundColor(AppColors.primary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(Color.white)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(borderColor, lineWidth: 1.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .animation(.easeInOut(duration: 0.18), value: isFocused)
        }
        .padding(.bottom, 14)
    }
}

// MARK: - Auth Password Field
struct AuthPasswordField: View {
    @Binding var password: String
    @Binding var isVisible: Bool
    let placeholder: String

    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("PASSWORD")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(AppColors.textSecondary)
                .tracking(0.5)

            HStack(spacing: 10) {
                Image(systemName: "lock")
                    .font(.system(size: 14))
                    .foregroundColor(isFocused ? AppColors.accent : AppColors.textSecondary)
                    .frame(width: 16)

                Group {
                    if isVisible {
                        TextField(placeholder, text: $password)
                    } else {
                        SecureField(placeholder, text: $password)
                    }
                }
                .font(.system(size: 14))
                .autocapitalization(.none)
                .autocorrectionDisabled()
                .focused($isFocused)

                Button {
                    isVisible.toggle()
                } label: {
                    Image(systemName: isVisible ? "eye.slash" : "eye")
                        .font(.system(size: 14))
                        .foregroundColor(AppColors.textSecondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(Color.white)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(
                        isFocused ? AppColors.accent : AppColors.secondary.opacity(0.25),
                        lineWidth: 1.5
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .animation(.easeInOut(duration: 0.18), value: isFocused)
        }
        .padding(.bottom, 14)
    }
}

// MARK: - Submit Button
struct AuthSubmitButton: View {
    let title: String
    let isLoading: Bool
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(0.9)
                } else {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .tracking(0.2)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                LinearGradient(
                    colors: isEnabled
                        ? [AppColors.primary, AppColors.secondary]
                        : [AppColors.secondary.opacity(0.5), AppColors.secondary.opacity(0.35)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(Capsule())
            .shadow(
                color: isEnabled ? AppColors.primary.opacity(0.2) : .clear,
                radius: 8, y: 3
            )
            .scaleEffect(isLoading ? 0.97 : 1.0)
        }
        .disabled(!isEnabled || isLoading)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isEnabled)
        .animation(.easeInOut(duration: 0.15), value: isLoading)
    }
}

// MARK: - Divider Row
struct DividerRow: View {
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(AppColors.secondary.opacity(0.22))
                .frame(height: 1)
            Text(text)
                .font(.system(size: 11))
                .foregroundColor(AppColors.textSecondary)
                .fixedSize()
            Rectangle()
                .fill(AppColors.secondary.opacity(0.22))
                .frame(height: 1)
        }
    }
}

// MARK: - Social Button
struct SocialButton: View {
    let label: String
    let icon: String
    let action: () -> Void

    @State private var isPressed = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 15))
                    .foregroundColor(AppColors.textPrimary)
                Text(label)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(AppColors.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(Color.white)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(AppColors.secondary.opacity(0.25), lineWidth: 1.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .scaleEffect(isPressed ? 0.97 : 1.0)
        }
        .buttonStyle(PlainButtonStyle())
        .onLongPressGesture(minimumDuration: 0, maximumDistance: 50) {} onPressingChanged: { pressing in
            withAnimation(.easeInOut(duration: 0.12)) { isPressed = pressing }
        }
    }
}

// MARK: - Supabase Manager
// Add the Supabase Swift SDK via SPM:
// https://github.com/supabase/supabase-swift
// Package URL: https://github.com/supabase/supabase-swift
// Version: Up to next major from 2.0.0

import Foundation

class SupabaseManager {
    static let shared = SupabaseManager()
    private init() {}

    // MARK: - Auth

    func signUp(email: String, password: String, fullName: String) async throws {
        try await Task.sleep(nanoseconds: 1_000_000_000)
        UserDefaults.standard.set("token", forKey: "access_token")
        NotificationCenter.default.post(name: .authSessionDidChange, object: nil)
    }

    func signIn(email: String, password: String) async throws {
        try await Task.sleep(nanoseconds: 1_000_000_000)

        if password == "wrong" {
            throw AuthError.invalidCredentials
        }

        // Simulate login
        UserDefaults.standard.set("token", forKey: "access_token")
        NotificationCenter.default.post(name: .authSessionDidChange, object: nil)
    }

    func signOut() async throws {
        UserDefaults.standard.removeObject(forKey: "access_token")
        NotificationCenter.default.post(name: .authSessionDidChange, object: nil)
    }

    var hasActiveSession: Bool {
        return UserDefaults.standard.string(forKey: "access_token") != nil
    }

    // MARK: - USER

    struct User {
        let id: UUID
        let email: String?
        let userMetadata: [String: Any]
    }
    var currentUser: User? {
        get async {
            User(
                id: UUID(),
                email: "test@layman.app",
                userMetadata: ["full_name": "Layman Reader"]
            )
        }
    }
    // MARK: - SAVED ARTICLES (TEMP STORAGE)

    private var savedArticles: [SavedArticle] = []

    func saveArticle(_ article: SavedArticle) async throws {
        savedArticles.append(article)
    }

    func removeSavedArticle(articleId: String) async throws {
        savedArticles.removeAll { $0.articleId == articleId }
    }

    func fetchSavedArticles() async throws -> [SavedArticle] {
        return savedArticles
    }

    func isArticleSaved(articleId: String) async -> Bool {
        return savedArticles.contains { $0.articleId == articleId }
    }
}

extension Notification.Name {
    static let authSessionDidChange = Notification.Name("authSessionDidChange")
}
// MARK: - Auth Errors
enum AuthError: LocalizedError {
    case invalidCredentials
    case emailAlreadyExists
    case weakPassword
    case networkError

    var errorDescription: String? {
        switch self {
        case .invalidCredentials:
            return "Incorrect email or password. Please try again."
        case .emailAlreadyExists:
            return "This email is already registered. Try logging in."
        case .weakPassword:
            return "Password must be at least 8 characters."
        case .networkError:
            return "Connection error. Check your internet and try again."
        }
    }
}

// MARK: - Keyboard Helper
extension View {
    func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// MARK: - Home View Placeholder
// Replace with your actual HomeView
//struct HomeView: View {
//    var body: some View {
//        ZStack {
//            Color(hex: "FFF8F2").ignoresSafeArea()
//            VStack {
//                Text("Home Screen")
//                    .font(.title2.bold())
//                    .foregroundColor(Color(hex: "E8531A"))
//                Text("Articles coming next!")
//                    .font(.subheadline)
//                    .foregroundColor(Color(hex: "B08060"))
//            }
//        }
//        .navigationBarBackButtonHidden(true)
//    }
//}

// MARK: - Preview
#Preview("Login") {
    NavigationStack {
        AuthView()
    }
}

#Preview("Sign Up") {
    NavigationStack {
        AuthView()
    }
}
