//
//  Welcome.swift
//  Layman
//
//  Created by Abhinav Kumar on 23/04/26.
//

import Foundation
import SwiftUI


struct WelcomeView: View {
    @State private var dragOffset: CGFloat = 0
    @State private var isDragging = false
    @State private var navigateToAuth = false
    @State private var logoScale: CGFloat = 0.7
    @State private var logoOpacity: Double = 0
    @State private var sloganOpacity: Double = 0
    @State private var cardsOpacity: Double = 0
    @State private var swipeOpacity: Double = 0


    @State private var card1Offset: CGFloat = 0
    @State private var card2Offset: CGFloat = 0
    @State private var card3Offset: CGFloat = 0

    let swipeThreshold: CGFloat = 220

    var body: some View {
        NavigationStack {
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
                .ignoresSafeArea()


                DecorativeCircles()

                // MARK: Main Content
                VStack(spacing: 0) {
                    Spacer().frame(height: 60)

                    // Logo Mark + App Name
                    VStack(spacing: 16) {
                        LogoMark()

                        Text("Layman")
                            .font(.custom("Georgia-Bold", size: 48))
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.1), radius: 8, y: 4)

                        SloganText()
                            .opacity(sloganOpacity)
                    }
                    .scaleEffect(logoScale)
                    .opacity(logoOpacity)

                    Spacer()


                    FloatingCardsView(
                        card1Offset: card1Offset,
                        card2Offset: card2Offset,
                        card3Offset: card3Offset
                    )
                    .opacity(cardsOpacity)

                    Spacer()

 
                    VStack(spacing: 12) {
                        SwipeButton(
                            dragOffset: $dragOffset,
                            isDragging: $isDragging,
                            navigateToAuth: $navigateToAuth,
                            swipeThreshold: swipeThreshold
                        )

                        Text("No jargon. No fluff. Just the good stuff.")
                            .font(.custom("", size: 12))
                            .foregroundColor(.white.opacity(0.55))
                            .tracking(0.3)
                    }
                    .opacity(swipeOpacity)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 52)
                }
            }
            .navigationDestination(isPresented: $navigateToAuth) {
                AuthView()
            }
            .onAppear {
                startEntryAnimations()
                startFloatingAnimations()
            }
        }
    }


    private func startEntryAnimations() {
        withAnimation(.spring(response: 0.7, dampingFraction: 0.7).delay(0.1)) {
            logoScale = 1.0
            logoOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 0.6).delay(0.4)) {
            sloganOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 0.6).delay(0.6)) {
            cardsOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 0.6).delay(0.8)) {
            swipeOpacity = 1.0
        }
    }

   
    private func startFloatingAnimations() {
        withAnimation(.easeInOut(duration: 3.8).repeatForever(autoreverses: true)) {
            card1Offset = -6
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation(.easeInOut(duration: 4.2).repeatForever(autoreverses: true)) {
                card2Offset = -8
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            withAnimation(.easeInOut(duration: 3.5).repeatForever(autoreverses: true)) {
                card3Offset = -6
            }
        }
    }
}


struct DecorativeCircles: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.07))
                    .frame(width: 340, height: 340)
                    .offset(x: geo.size.width - 80, y: -80)

                Circle()
                    .fill(Color.white.opacity(0.06))
                    .frame(width: 220, height: 220)
                    .offset(x: -60, y: geo.size.height - 160)
            }
        }
        .ignoresSafeArea()
    }
}


struct LogoMark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.22))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(Color.white.opacity(0.4), lineWidth: 1.5)
                )
                .frame(width: 72, height: 72)

            VStack(alignment: .leading, spacing: 5) {
                Capsule()
                    .fill(Color.white.opacity(0.9))
                    .frame(width: 28, height: 3)
                Capsule()
                    .fill(Color.white)
                    .frame(width: 36, height: 3)
                Capsule()
                    .fill(Color.white.opacity(0.9))
                    .frame(width: 24, height: 3)
                Capsule()
                    .fill(Color.white.opacity(0.7))
                    .frame(width: 18, height: 3)
            }
        }
    }
}


struct SloganText: View {
    var body: some View {
        VStack(spacing: 2) {
            Text("Business, tech & startups")
                .font(.system(size: 16, weight: .regular))
                .foregroundColor(.white.opacity(0.85))
            HStack(spacing: 4) {
                Text("made")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundColor(.white.opacity(0.85))
                Text("simple")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
            }
        }
        .multilineTextAlignment(.center)
    }
}


struct FloatingCardsView: View {
    let card1Offset: CGFloat
    let card2Offset: CGFloat
    let card3Offset: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Card 1 — top left
            ArticlePreviewCard(
                category: "Tech",
                headline: "OpenAI just raised $40B — here's what that means for you"
            )
            .frame(width: 190)
            .offset(x: 10, y: 0)
            .offset(y: card1Offset)

            // Card 2 — middle right
            ArticlePreviewCard(
                category: "Startups",
                headline: "This tiny app just beat Google at its own game"
            )
            .frame(width: 158)
            .offset(x: 148, y: 80)
            .offset(y: card2Offset)

            // Card 3 — bottom left
            ArticlePreviewCard(
                category: "Business",
                headline: "Why Apple is quietly building a bank"
            )
            .frame(width: 145)
            .offset(x: 20, y: 158)
            .offset(y: card3Offset)
        }
        .frame(width: 310, height: 240)
    }
}


struct ArticlePreviewCard: View {
    let category: String
    let headline: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Circle()
                    .fill(AppColors.accent)
                    .frame(width: 6, height: 6)
                Text(category.uppercased())
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.white.opacity(0.6))
                    .tracking(1.0)
            }
            Text(headline)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.95))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.18))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.32), lineWidth: 1.5)
                )
        )
        .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
    }
}

// MARK: - Swipe to Get Started Button
struct SwipeButton: View {
    @Binding var dragOffset: CGFloat
    @Binding var isDragging: Bool
    @Binding var navigateToAuth: Bool
    let swipeThreshold: CGFloat

    // Arrow pulse animation
    @State private var arrowOpacity1: Double = 0.3
    @State private var arrowOpacity2: Double = 0.3
    @State private var arrowOpacity3: Double = 0.3
    @State private var thumbPulse: CGFloat = 1.0

    private let trackPadding: CGFloat = 8
    private let thumbSize: CGFloat = 44

    var body: some View {
        ZStack(alignment: .leading) {
            // Track
            RoundedRectangle(cornerRadius: 50)
                .fill(Color.white.opacity(0.18))
                .overlay(
                    RoundedRectangle(cornerRadius: 50)
                        .stroke(Color.white.opacity(0.35), lineWidth: 1.5)
                )
                .frame(height: 58)

            // Label (fades as thumb moves right)
            HStack {
                Spacer()
                Text("Swipe to get started")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white.opacity(0.85))
                    .tracking(0.2)
                Spacer()
            }
            .opacity(1.0 - (dragOffset / swipeThreshold) * 1.4)

            // Arrow indicators (right side)
            HStack(spacing: 3) {
                Spacer()
                Text("›").font(.system(size: 18)).foregroundColor(.white.opacity(arrowOpacity1))
                Text("›").font(.system(size: 18)).foregroundColor(.white.opacity(arrowOpacity2))
                Text("›").font(.system(size: 18)).foregroundColor(.white.opacity(arrowOpacity3))
            }
            .padding(.trailing, 16)
            .opacity(1.0 - (dragOffset / swipeThreshold) * 1.8)

            // Sliding thumb
            Circle()
                .fill(Color.white)
                .frame(width: thumbSize, height: thumbSize)
                .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                .overlay(
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppColors.primary)
                )
                .scaleEffect(thumbPulse)
                .offset(x: trackPadding + dragOffset)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            isDragging = true
                            let newOffset = max(0, min(value.translation.width, swipeThreshold))
                            dragOffset = newOffset
                        }
                        .onEnded { value in
                            if dragOffset >= swipeThreshold {
                                let impact = UIImpactFeedbackGenerator(style: .medium)
                                impact.impactOccurred()
                                navigateToAuth = true
                                dragOffset = 0
                            } else {
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                                    dragOffset = 0
                                }
                            }
                            isDragging = false
                        }
                )
        }
        .onAppear {
            startArrowAnimation()
            startThumbPulse()
        }
    }

    private func startArrowAnimation() {
        withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
            arrowOpacity1 = 0.9
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                arrowOpacity2 = 0.9
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                arrowOpacity3 = 0.9
            }
        }
    }

    private func startThumbPulse() {
        withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
            thumbPulse = 1.05
        }
    }
}

// MARK: - Auth View Placeholder
// Replace this with your actual AuthView
/*struct AuthView: View {
    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()
            Text("Auth Screen")
                .font(.title)
                .foregroundColor(AppColors.primary)
        }
        .navigationBarBackButtonHidden(false)
    }
}*/

// MARK: - Color Hex Extension
extension Color {
    init(hex: String) {
        let scanner = Scanner(string: hex)
        scanner.currentIndex = hex.startIndex
        var rgb: UInt64 = 0
        scanner.scanHexInt64(&rgb)
        let r = Double((rgb >> 16) & 0xFF) / 255
        let g = Double((rgb >> 8) & 0xFF) / 255
        let b = Double(rgb & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - Preview
#Preview {
    WelcomeView()
}
