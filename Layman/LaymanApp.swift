import SwiftUI

@main
struct LaymanApp: App {
    @State private var isLoggedIn = false
    @State private var isChecking = true

    var body: some Scene {
        WindowGroup {
            Group {
                if isChecking {
                    SplashView()
                } else if isLoggedIn {
                   HomeView()
                } else {
                    WelcomeView()
                }
            }
            .task {
                refreshSessionState(animated: true)
            }
            .onReceive(NotificationCenter.default.publisher(for: .authSessionDidChange)) { _ in
                refreshSessionState(animated: true)
            }
        }
    }

    private func refreshSessionState(animated: Bool) {
        isLoggedIn = SupabaseManager.shared.hasActiveSession
        if animated {
            withAnimation(.easeInOut(duration: 0.4)) {
                isChecking = false
            }
        } else {
            isChecking = false
        }
    }
}


struct SplashView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: AppColors.primary, location: 0.0),
                    .init(color: AppColors.secondary, location: 0.4),
                    .init(color: AppColors.accent, location: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 12) {
            
                ZStack {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color.white.opacity(0.22))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(Color.white.opacity(0.4), lineWidth: 1.5)
                        )
                        .frame(width: 72, height: 72)

                    VStack(alignment: .leading, spacing: 5) {
                        Capsule().fill(Color.white.opacity(0.9)).frame(width: 28, height: 3)
                        Capsule().fill(Color.white).frame(width: 36, height: 3)
                        Capsule().fill(Color.white.opacity(0.9)).frame(width: 24, height: 3)
                        Capsule().fill(Color.white.opacity(0.7)).frame(width: 18, height: 3)
                    }
                }

                Text("Layman")
                    .font(.custom("Georgia-Bold", size: 40))
                    .foregroundColor(.white)

                ProgressView()
                    .tint(.white.opacity(0.7))
                    .scaleEffect(0.8)
                    .padding(.top, 8)
            }
        }
    }
}

