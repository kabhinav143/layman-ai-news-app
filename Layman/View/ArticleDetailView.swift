//
//  ArticleDetailView.swift
//  Layman
//
//  Created by Abhinav Kumar on 23/04/26.
//


import SwiftUI
import SafariServices

// MARK: - Article Detail View
struct ArticleDetailView: View {
    let article: Article

    @Environment(\.dismiss) private var dismiss
    @State private var currentCard = 0
    @State private var isSaved = false
    @State private var showSafari = false
    @State private var showAskLayman = false
    @State private var summaryCards: [SummaryCard] = []
    @State private var isGeneratingSummary = true
    @State private var summaryErrorMessage: String?
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            AppColors.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // TOP BAR
                DetailTopBar(
                    onBack: { dismiss() },
                    onLink: { showSafari = true },
                    isSaved: isSaved,
                    onSave: { toggleSave() },
                    onShare: { shareArticle() }
                )

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {

                        // HEADLINE — exactly 2 lines
                        Text(article.shortTitle)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(AppColors.textPrimary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, AppColors.standardPadding)
                            .padding(.bottom, 14)

                        // ARTICLE IMAGE
                        ArticleHeroImage(article: article)
                            .padding(.horizontal, AppColors.standardPadding)
                            .padding(.bottom, AppColors.standardPadding)

                        // SUMMARY LABEL
                        HStack {
                            Text("SUMMARY")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(AppColors.textSecondary)
                                .tracking(0.8)
                            Spacer()
                            Text("\(summaryCards.isEmpty ? 0 : currentCard + 1) of \(max(summaryCards.count, 3))")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(AppColors.textSecondary)
                        }
                        .padding(.horizontal, AppColors.standardPadding)
                        .padding(.bottom, 10)

                        // CONTENT CARDS
                        if isGeneratingSummary {
                            SummaryLoadingCard()
                                .padding(.horizontal, AppColors.standardPadding)
                        } else if let summaryErrorMessage {
                            SummaryErrorCard(message: summaryErrorMessage)
                                .padding(.horizontal, AppColors.standardPadding)
                        } else {
                            ContentCardsStack(
                                cards: summaryCards,
                                currentCard: $currentCard,
                                dragOffset: $dragOffset
                            )
                            .padding(.horizontal, AppColors.standardPadding)
                        }

                        // PAGE DOTS
                        HStack(spacing: 5) {
                            ForEach(0..<3, id: \.self) { i in
                                Capsule()
                                    .fill(i == currentCard
                                          ? AppColors.primary
                                          : AppColors.secondary.opacity(0.3))
                                    .frame(width: i == currentCard ? 18 : 6, height: 6)
                                    .animation(.spring(response: 0.3), value: currentCard)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                        .padding(.bottom, 100) // space for floating button
                    }
                    .padding(.top, 4)
                }
            }

            // FLOATING ASK LAYMAN BUTTON
            AskLaymanButton {
                showAskLayman = true
            }
            .padding(.horizontal, AppColors.standardPadding)
            .padding(.bottom, 24)
        }
        .navigationBarHidden(true)
        .navigationBarBackButtonHidden(true)
        .simultaneousGesture(
            DragGesture(minimumDistance: 20, coordinateSpace: .local)
                .onEnded { value in
                    if value.translation.width > 100 && abs(value.translation.height) < 80 {
                        dismiss()
                    }
                }
        )
        .sheet(isPresented: $showSafari) {
            if let url = validatedSourceURL {
                SafariView(url: url)
                    .ignoresSafeArea()
            }
        }
        .sheet(isPresented: $showAskLayman) {
            AskLaymanView(article: article)
        }
        .task {
            await checkSavedStatus()
            await generateSummary()
        }
    }

    // MARK: - Helpers
    private func toggleSave() {
        withAnimation(.spring(response: 0.3)) {
            isSaved.toggle()
        }
        let impact = UIImpactFeedbackGenerator(style: .medium)
        impact.impactOccurred()
        Task {
            if isSaved {
                if let user = await SupabaseManager.shared.currentUser {
                    let saved = SavedArticle(
                        userId: user.id.uuidString,
                        articleId: article.id,
                        title: article.title,
                        description: article.description,
                        imageUrl: article.imageUrl,
                        sourceUrl: article.sourceUrl,
                        category: article.category?.first,
                        savedAt: nil
                    )
                    try? await SupabaseManager.shared.saveArticle(saved)
                }
            } else {
                try? await SupabaseManager.shared.removeSavedArticle(articleId: article.id)
            }
        }
    }

    private func shareArticle() {
        guard let url = validatedSourceURL else { return }
        let activity = UIActivityViewController(
            activityItems: [article.title, url],
            applicationActivities: nil
        )
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first,
           let rootVC = window.rootViewController {
            rootVC.present(activity, animated: true)
        }
    }

    private func checkSavedStatus() async {
        isSaved = await SupabaseManager.shared.isArticleSaved(articleId: article.id)
    }

    private func generateSummary() async {
        isGeneratingSummary = true
        summaryErrorMessage = nil
        let generatedCards = await AIService.shared.generateSummaryCards(for: article)
        summaryCards = generatedCards
        currentCard = 0
        if generatedCards.isEmpty {
            summaryErrorMessage = "Couldn't generate summary"
        }
        isGeneratingSummary = false
    }

    private var validatedSourceURL: URL? {
        guard let source = article.sourceUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
              !source.isEmpty,
              let url = URL(string: source),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme) else {
            return nil
        }
        return url
    }
}

// MARK: - Detail Top Bar
struct DetailTopBar: View {
    let onBack: () -> Void
    let onLink: () -> Void
    let isSaved: Bool
    let onSave: () -> Void
    let onShare: () -> Void

    var body: some View {
        HStack {
            // Back
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(AppColors.textSecondary)
                    .padding(9)
                    .background(AppColors.secondary.opacity(0.14))
                    .clipShape(Circle())
            }

            Spacer()

            HStack(spacing: 10) {
                // Original article link
                Button(action: onLink) {
                    Image(systemName: "safari")
                        .font(.system(size: 14))
                        .foregroundColor(AppColors.textSecondary)
                        .padding(9)
                        .background(AppColors.secondary.opacity(0.14))
                        .clipShape(Circle())
                }

                // Bookmark
                Button(action: onSave) {
                    Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 14))
                        .foregroundColor(isSaved ? AppColors.primary : AppColors.textSecondary)
                        .padding(9)
                        .background(isSaved ? AppColors.accent.opacity(0.18) : AppColors.secondary.opacity(0.14))
                        .clipShape(Circle())
                }
                .scaleEffect(isSaved ? 1.1 : 1.0)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isSaved)

                // Share
                Button(action: onShare) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 14))
                        .foregroundColor(AppColors.textSecondary)
                        .padding(9)
                        .background(AppColors.secondary.opacity(0.14))
                        .clipShape(Circle())
                }
            }
        }
        .padding(.horizontal, AppColors.standardPadding)
        .padding(.vertical, 10)
    }
}

// MARK: - Article Hero Image
struct ArticleHeroImage: View {
    let article: Article

    var fallbackView: some View {
        LinearGradient(
            colors: [
                AppColors.primary.opacity(0.7),
                AppColors.secondary.opacity(0.7)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var validatedImageURL: URL? {
        guard let urlString = article.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty,
              let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme) else {
            return nil
        }
        return url
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let imageURL = validatedImageURL {
                AsyncImage(url: imageURL) { phase in
                    switch phase {
                    case .empty:
                        ProgressView()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                            .frame(height: 190)
                            .clipped()
                    case .failure:
                        fallbackView
                    @unknown default:
                        fallbackView
                    }
                }
            } else {
                fallbackView
            }

            // Bottom gradient
            LinearGradient(
                colors: [.clear, .black.opacity(0.6)],
                startPoint: .center,
                endPoint: .bottom
            )

            HStack {
                if let source = article.sourceName {
                    Text("\(source) · \(article.timeAgo)")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.75))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.3))
                        .clipShape(Capsule())
                }
                Spacer()
                Text("3 min read")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.65))
            }
            .padding(12)
        }
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: AppColors.elevatedCornerRadius))
        .shadow(color: AppColors.subtleShadow, radius: 8, y: 3)
    }
}

// MARK: - Summary Card Model
struct SummaryCard: Identifiable {
    let id = UUID()
    let partNumber: Int
    let text: String
}

// MARK: - Content Cards Stack (Swipeable)
struct ContentCardsStack: View {
    let cards: [SummaryCard]
    @Binding var currentCard: Int
    @Binding var dragOffset: CGFloat

    var body: some View {
        ZStack {
            // Back cards (visual stack effect)
            ForEach(min(currentCard + 2, cards.count - 1) ... max(currentCard + 2, cards.count - 1), id: \.self) { i in
                if i < cards.count && i > currentCard {
                    ContentCard(card: cards[i], isActive: false)
                        .offset(x: CGFloat(i - currentCard) * 8)
                        .scaleEffect(1.0 - CGFloat(i - currentCard) * 0.03)
                        .zIndex(Double(cards.count - i))
                }
            }

            // Front (active) card
            if currentCard < cards.count {
                ContentCard(card: cards[currentCard], isActive: true)
                    .offset(x: dragOffset)
                    .rotationEffect(.degrees(dragOffset / 20))
                    .zIndex(Double(cards.count + 1))
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                dragOffset = value.translation.width
                            }
                            .onEnded { value in
                                let threshold: CGFloat = 80
                                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                                    if value.translation.width < -threshold && currentCard < cards.count - 1 {
                                        currentCard += 1
                                        let impact = UIImpactFeedbackGenerator(style: .light)
                                        impact.impactOccurred()
                                    } else if value.translation.width > threshold && currentCard > 0 {
                                        currentCard -= 1
                                        let impact = UIImpactFeedbackGenerator(style: .light)
                                        impact.impactOccurred()
                                    }
                                    dragOffset = 0
                                }
                            }
                    )
            }
        }
        .frame(height: 160)
    }
}

// MARK: - Single Content Card
struct ContentCard: View {
    let card: SummaryCard
    let isActive: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("PART \(card.partNumber) OF 3")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(AppColors.primary)
                .tracking(0.7)
                .padding(.bottom, 10)

            Text(card.text)
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(AppColors.textPrimary)
                .lineSpacing(4)
                .lineLimit(6)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()

            if isActive && card.partNumber < 3 {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 9))
                        .foregroundColor(AppColors.textSecondary)
                    Text("Swipe for next part")
                        .font(.system(size: 10))
                        .foregroundColor(AppColors.textSecondary)
                }
            } else if isActive && card.partNumber == 3 {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 10))
                        .foregroundColor(AppColors.primary)
                    Text("You're all caught up!")
                        .font(.system(size: 10))
                        .foregroundColor(AppColors.primary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(AppColors.secondary.opacity(0.25), lineWidth: 1.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: AppColors.subtleShadow, radius: 8, y: 3)
    }
}

// MARK: - Summary Loading Card
struct SummaryLoadingCard: View {
    @State private var shimmer = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("GENERATING SUMMARY...")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(AppColors.primary)
                .tracking(0.7)

            ForEach(0..<4, id: \.self) { i in
                RoundedRectangle(cornerRadius: 4)
                    .fill(AppColors.secondary.opacity(0.18))
                    .frame(height: 12)
                    .frame(maxWidth: i == 3 ? .infinity * 0.6 : .infinity)
                    .opacity(shimmer ? 0.4 : 0.8)
                    .animation(.easeInOut(duration: 0.9).repeatForever().delay(Double(i) * 0.1), value: shimmer)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .frame(height: 160)
        .background(Color.white)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(AppColors.secondary.opacity(0.25), lineWidth: 1.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: AppColors.subtleShadow, radius: 8, y: 3)
        .onAppear { shimmer = true }
    }
}

// MARK: - Summary Error Card
struct SummaryErrorCard: View {
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("SUMMARY UNAVAILABLE")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(AppColors.textSecondary)
                .tracking(0.8)
            Text(message)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(AppColors.textPrimary)
            Text("Please try again in a moment.")
                .font(.system(size: 12))
                .foregroundColor(AppColors.textSecondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 160, alignment: .topLeading)
        .background(Color.white)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(AppColors.secondary.opacity(0.25), lineWidth: 1.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
    }
}

// MARK: - Ask Layman Floating Button
struct AskLaymanButton: View {
    let action: () -> Void
    @State private var pulse = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.25))
                        .frame(width: 34, height: 34)
                    Image(systemName: "questionmark.bubble.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("Ask Layman")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                    Text("Got questions? I've got answers")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.75))
                }

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.8))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(
                LinearGradient(
                    colors: [AppColors.primary, AppColors.secondary],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 50))
            .shadow(color: AppColors.primary.opacity(0.2), radius: 8, y: 3)
            .scaleEffect(pulse ? 1.02 : 1.0)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

// MARK: - Safari View (In-App Browser)
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let config = SFSafariViewController.Configuration()
        config.entersReaderIfAvailable = true
        let vc = SFSafariViewController(url: url, configuration: config)
        vc.preferredBarTintColor = UIColor(AppColors.background)
        vc.preferredControlTintColor = UIColor(AppColors.primary)
        return vc
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

// MARK: - AI Service (Summary + Chat)
class AIService {
    static let shared = AIService()
    private init() {}

    // Groq free tier — get key at console.groq.com
    private let apiKey: String = {
        Bundle.main.infoDictionary?["GROQ_API_KEY"] as? String ?? ""
    }()
    private let model = "llama-3.3-70b-versatile"
    private let baseURL = "https://api.groq.com/openai/v1/chat/completions"

    // MARK: Generate 3 summary cards
    func generateSummaryCards(for article: Article) async -> [SummaryCard] {
        let content = article.description ?? article.title
        let prompt = """
        Summarize this news article in exactly 3 parts. Each part must be 28-35 words, written in simple casual everyday language (layman's terms) - no jargon. Be conversational and fun. Return ONLY valid JSON (no markdown, no explanation, no surrounding text) in this exact format:
        {"part1": "...", "part2": "...", "part3": "..."}

        Article: \(content)
        """

        do {
            let response = try await callGroq(prompt: prompt, maxTokens: 300)
            let cleaned = cleanJSONResponse(response)

            guard let data = cleaned.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: String] else {
                return fallbackCards(for: article)
            }

            let cards = [
                SummaryCard(partNumber: 1, text: json["part1"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""),
                SummaryCard(partNumber: 2, text: json["part2"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""),
                SummaryCard(partNumber: 3, text: json["part3"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "")
            ].filter { !$0.text.isEmpty }

            return cards.isEmpty ? fallbackCards(for: article) : cards
        } catch {
            return []
        }
    }

    // MARK: Chat response
    func chat(messages: [[String: String]], articleContext: String) async -> String {
        let systemPrompt = """
        You are Layman, a friendly news assistant. Answer questions about the article below in 1-2 sentences max. Use simple, casual everyday language. No jargon.
        
        Article context: \(articleContext)
        """

        var fullMessages: [[String: String]] = [
            ["role": "system", "content": systemPrompt]
        ]
        fullMessages.append(contentsOf: messages)

        return (try? await callGroq(messages: fullMessages, maxTokens: 150))
            ?? "Sorry, I couldn't fetch that answer. Try again!"
    }

    // MARK: Generate question suggestions
    func generateSuggestions(for article: Article) async -> [String] {
        let prompt = """
        Based on this article, generate exactly 3 short curious questions a reader might ask. Keep each under 8 words, conversational tone. Return ONLY valid JSON array with no extra text:
        ["q1", "q2", "q3"]

        Article: \(article.title). \(article.description ?? "")
        """

        guard let response = try? await callGroq(prompt: prompt, maxTokens: 150) else {
            return [
                "Who is behind this?",
                "How does this affect me?",
                "What happens next?"
            ]
        }

        let cleaned = cleanJSONResponse(response)
        guard let data = cleaned.data(using: .utf8),
              let questions = try? JSONSerialization.jsonObject(with: data) as? [String] else {
            return [
                "Who is behind this?",
                "How does this affect me?",
                "What happens next?"
            ]
        }
        return Array(questions.prefix(3))
    }

    // MARK: - Core Groq API call
    private func callGroq(prompt: String, maxTokens: Int) async throws -> String {
        try await callGroq(
            messages: [["role": "user", "content": prompt]],
            maxTokens: maxTokens
        )
    }

    private func callGroq(messages: [[String: String]], maxTokens: Int) async throws -> String {
        guard let url = URL(string: baseURL) else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "messages": messages,
            "max_tokens": maxTokens,
            "temperature": 0.7
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            throw URLError(.badServerResponse)
        }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let choices = json?["choices"] as? [[String: Any]]
        let message = choices?.first?["message"] as? [String: Any]
        return message?["content"] as? String ?? ""
    }

    private func cleanJSONResponse(_ response: String) -> String {
        var cleaned = response.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```json") {
            cleaned = String(cleaned.dropFirst(7))
        } else if cleaned.hasPrefix("```") {
            cleaned = String(cleaned.dropFirst(3))
        }
        if cleaned.hasSuffix("```") {
            cleaned = String(cleaned.dropLast(3))
        }
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Fallback cards when no API key
    private func fallbackCards(for article: Article) -> [SummaryCard] {
        let text = article.description ?? article.title
        let words = text.split(separator: " ").map(String.init)
        let chunkSize = max(words.count / 3, 10)

        func chunk(_ i: Int) -> String {
            let start = i * chunkSize
            let end = min(start + chunkSize, words.count)
            guard start < words.count else { return text }
            return words[start..<end].joined(separator: " ")
        }

        return [
            SummaryCard(partNumber: 1, text: chunk(0)),
            SummaryCard(partNumber: 2, text: chunk(1)),
            SummaryCard(partNumber: 3, text: chunk(2))
        ]
    }
}
