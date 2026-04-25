//
//  Article.swift
//  Layman
//
//  Created by Abhinav Kumar on 23/04/26.
//


import SwiftUI
import Foundation
import Combine

struct Article: Identifiable, Codable , Hashable{
    let id: String
    let title: String
    let description: String?
    let content: String?
    let imageUrl: String?
    let sourceUrl: String?
    let sourceName: String?
    let category: [String]?
    let publishedAt: String?

    enum CodingKeys: String, CodingKey {
        case id = "article_id"
        case title
        case description = "description"
        case content
        case imageUrl = "image_url"
        case sourceUrl = "link"
        case sourceName = "source_name"
        case category = "category"
        case publishedAt = "pubDate"
    }


    var shortTitle: String {
        title.count > 80 ? String(title.prefix(80)) + "..." : title
    }

    var timeAgo: String {
        guard let date = publishedAt else { return "" }
       
        return date.prefix(10).description
    }
}

// MARK: - NewsData API Response
struct NewsResponse: Codable {
    let status: String
    let results: [Article]?
}

// MARK: - News Service
class NewsService: ObservableObject {
    @Published var featuredArticles: [Article] = []
    @Published var todaysPicks: [Article] = []
    @Published var isLoading = false
    @Published var errorMessage: String? = nil
    private var hasLoadedOnce = false

   
    private let apiKey: String = {
        Bundle.main.infoDictionary?["NEWS_API_KEY"] as? String ?? "pub_a3c416671af6499499f1632ebecb83e0"
    }()

    private let baseURL = "https://newsdata.io/api/1/news"

    @MainActor
    func fetchArticles() async {
        if hasLoadedOnce && !featuredArticles.isEmpty && !todaysPicks.isEmpty {
            return
        }
        isLoading = true
        errorMessage = nil

        do {
            let articles = try await fetchNews(categories: "technology,business")
            featuredArticles = Array(articles.prefix(5))
            todaysPicks = Array(articles.dropFirst(5).prefix(20))
            hasLoadedOnce = true
        } catch {
            errorMessage = "Couldn't load articles. Pull to refresh."
        }

        isLoading = false
    }

    private func fetchNews(categories: String) async throws -> [Article] {
        guard var components = URLComponents(string: baseURL) else {
            throw URLError(.badURL)
        }
        components.queryItems = [
            URLQueryItem(name: "apikey", value: apiKey),
            URLQueryItem(name: "category", value: categories),
            URLQueryItem(name: "language", value: "en")
        ]

        guard let url = components.url else {
            throw URLError(.badURL)
        }

        let (data, response) = try await URLSession.shared.data(from: url)
        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(NewsResponse.self, from: data)
        return decoded.results ?? []
    }
}

// MARK: - Home View Model
@MainActor
class HomeViewModel: ObservableObject {
    @Published var savedArticleIds: Set<String> = []
    let newsService = NewsService()

    func toggleSave(article: Article) {
        let impact = UIImpactFeedbackGenerator(style: .medium)
        impact.impactOccurred()
        Task {
            if savedArticleIds.contains(article.id) {
                savedArticleIds.remove(article.id)
                try? await SupabaseManager.shared.removeSavedArticle(articleId: article.id)
            } else {
                savedArticleIds.insert(article.id)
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
            }
        }
    }

    func loadSavedIds() {
        Task {
            let saved = (try? await SupabaseManager.shared.fetchSavedArticles()) ?? []
            savedArticleIds = Set(saved.map { $0.articleId })
        }
    }
}

// MARK: - Home View (Tab Container)
struct HomeView: View {
    @StateObject private var vm = HomeViewModel()
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            ArticlesTab(vm: vm)
                .tabItem {
                    Image(systemName: selectedTab == 0 ? "house.fill" : "house")
                    Text("Home")
                }
                .tag(0)

            SavedTab(vm: vm)
                .tabItem {
                    Image(systemName: selectedTab == 1 ? "bookmark.fill" : "bookmark")
                    Text("Saved")
                }
                .tag(1)

            ProfileTab()
                .tabItem {
                    Image(systemName: "person.circle")
                    Text("Profile")
                }
                .tag(2)
        }
        .tint(AppColors.primary)
        .onAppear { vm.loadSavedIds() }
    }
}

// MARK: - Articles Tab
struct ArticlesTab: View {
    @ObservedObject var vm: HomeViewModel
    @ObservedObject var newsService: NewsService
    @State private var searchText = ""
    @State private var selectedArticle: Article? = nil

    init(vm: HomeViewModel) {
        self.vm = vm
        self.newsService = vm.newsService
    }

    var filteredPicks: [Article] {
        if searchText.isEmpty { return newsService.todaysPicks }
        return newsService.todaysPicks.filter {
            $0.title.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                if newsService.isLoading && newsService.featuredArticles.isEmpty {
                    LoadingView()
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 0) {
                            // Search bar
                            SearchBar(text: $searchText)
                                .padding(.horizontal, AppColors.standardPadding)
                                .padding(.bottom, AppColors.compactPadding)

                            // Featured Carousel
                            if !newsService.featuredArticles.isEmpty && searchText.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("FEATURED")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(AppColors.textSecondary)
                                        .tracking(0.8)
                                        .padding(.horizontal, AppColors.standardPadding)

                                    FeaturedCarousel(
                                        articles: newsService.featuredArticles,
                                        savedIds: vm.savedArticleIds,
                                        onTap: { selectedArticle = $0 },
                                        onSave: { vm.toggleSave(article: $0) }
                                    )
                                }
                                .padding(.bottom, AppColors.standardPadding)
                            }

                            // Today's Picks
                            VStack(spacing: 0) {
                                HStack {
                                    Text("Today's Picks")
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundColor(AppColors.textPrimary)
                                    Spacer()
                                    Button("View All") {}
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(AppColors.primary)
                                }
                                .padding(.horizontal, AppColors.standardPadding)
                                .padding(.bottom, 12)

                                LazyVStack(spacing: 0) {
                                    if filteredPicks.isEmpty {
                                        EmptyArticlesStateView()
                                            .padding(.horizontal, AppColors.standardPadding)
                                            .padding(.top, AppColors.standardPadding)
                                    } else {
                                        ForEach(filteredPicks) { article in
                                            ArticleRow(
                                                article: article,
                                                isSaved: vm.savedArticleIds.contains(article.id),
                                                onSave: { vm.toggleSave(article: article) }
                                            )
                                            .onTapGesture { selectedArticle = article }
                                            .padding(.horizontal, AppColors.standardPadding)

                                            Divider()
                                                .background(AppColors.secondary.opacity(0.2))
                                                .padding(.horizontal, AppColors.standardPadding)
                                        }
                                    }
                                }
                            }

                            Spacer().frame(height: AppColors.standardPadding)
                        }
                        .padding(.top, 4)
                    }
                    .refreshable {
                        await newsService.fetchArticles()
                    }
                }
            }
            .overlay(alignment: .top) {
                if let errorMessage = newsService.errorMessage {
                    ErrorToast(message: errorMessage)
                        .padding(.horizontal, AppColors.standardPadding)
                        .padding(.top, 8)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Text("L")
                        .font(.custom("Georgia-Bold", size: 22))
                        .foregroundColor(AppColors.textPrimary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        withAnimation { searchText = searchText.isEmpty ? " " : "" }
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(AppColors.textSecondary)
                            .padding(8)
                            .background(AppColors.secondary.opacity(0.15))
                            .clipShape(Circle())
                    }
                }
            }
            .navigationDestination(item: $selectedArticle) { article in
                ArticleDetailView(article: article)
            }
        }
        .task { await newsService.fetchArticles() }
    }
}

// MARK: - Search Bar
struct SearchBar: View {
    @Binding var text: String
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14))
                .foregroundColor(AppColors.textSecondary)

            TextField("Search articles...", text: $text)
                .font(.system(size: 14))
                .focused($isFocused)

            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(AppColors.textSecondary)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.white)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(isFocused ? AppColors.accent : AppColors.secondary.opacity(0.25), lineWidth: 1.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .animation(.easeInOut(duration: 0.18), value: isFocused)
    }
}

// MARK: - Featured Carousel
struct FeaturedCarousel: View {
    let articles: [Article]
    let savedIds: Set<String>
    let onTap: (Article) -> Void
    let onSave: (Article) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: AppColors.compactPadding) {
                ForEach(articles) { article in
                    FeaturedCard(
                        article: article,
                        isSaved: savedIds.contains(article.id),
                        onSave: { onSave(article) }
                    )
                    .onTapGesture { onTap(article) }
                    .frame(width: 320)
                }
            }
            .padding(.horizontal, AppColors.standardPadding)
        }
        .frame(height: 200)
    }
}

// MARK: - Featured Card
struct FeaturedCard: View {
    let article: Article
    let isSaved: Bool
    let onSave: () -> Void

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
            // Background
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
                            .frame(height: 200)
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

            // Bottom gradient overlay
            LinearGradient(
                colors: [.clear, .black.opacity(0.75)],
                startPoint: .center,
                endPoint: .bottom
            )

            // Category pill
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    if let cat = article.category?.first {
                        Text(cat.uppercased())
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .tracking(0.8)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(AppColors.primary.opacity(0.9))
                            .clipShape(Capsule())
                    }
                    Spacer()
                    // Bookmark
                    Button(action: onSave) {
                        Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                            .font(.system(size: 14))
                            .foregroundColor(.white)
                            .padding(8)
                            .background(Color.black.opacity(0.3))
                            .clipShape(Circle())
                    }
                }
                    .padding(.horizontal, AppColors.compactPadding)
                    .padding(.top, AppColors.compactPadding)

                Spacer()

                VStack(alignment: .leading, spacing: 5) {
                    if let source = article.sourceName {
                        Text("\(source) · \(article.timeAgo)")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.65))
                    }
                    Text(article.shortTitle)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, AppColors.compactPadding)
                .padding(.bottom, AppColors.compactPadding)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(height: 200)
        .clipShape(RoundedRectangle(cornerRadius: AppColors.elevatedCornerRadius))
        .shadow(color: AppColors.subtleShadow, radius: 8, y: 3)
    }
}

// MARK: - Article Row (Today's Picks)
struct ArticleRow: View {
    let article: Article
    let isSaved: Bool
    let onSave: () -> Void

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
        HStack(spacing: 12) {
            // Thumbnail
            ZStack {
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
                                .frame(height: 68)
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
            }
            .frame(width: 68, height: 68)
            .clipShape(RoundedRectangle(cornerRadius: AppColors.standardCornerRadius))

            // Text
            VStack(alignment: .leading, spacing: 4) {
                if let cat = article.category?.first {
                    Text(cat.uppercased())
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(AppColors.primary)
                        .tracking(0.7)
                }

                Text(article.shortTitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                if let source = article.sourceName {
                    Text("\(source) · \(article.timeAgo)")
                        .font(.system(size: 10))
                        .foregroundColor(AppColors.textSecondary)
                }
            }

            Spacer()

            // Bookmark button
            Button(action: onSave) {
                Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                    .font(.system(size: 14))
                    .foregroundColor(isSaved ? AppColors.primary : AppColors.textSecondary)
                    .scaleEffect(isSaved ? 1.08 : 1.0)
                    .animation(.spring(response: 0.28, dampingFraction: 0.7), value: isSaved)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.vertical, 12)
    }
}

// MARK: - Loading View
struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .tint(AppColors.primary)
                .scaleEffect(1.2)
            Text("Loading articles...")
                .font(.system(size: 13))
                .foregroundColor(AppColors.textSecondary)
        }
    }
}

struct EmptyArticlesStateView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "newspaper")
                .font(.system(size: 34))
                .foregroundColor(AppColors.secondary.opacity(0.35))
            Text("No articles available")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(AppColors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: AppColors.subtleShadow, radius: 8, y: 3)
    }
}

struct ErrorToast: View {
    let message: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(AppColors.primary)
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(AppColors.textSecondary)
            Spacer()
        }
        .padding(16)
        .background(Color.white)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(AppColors.accent.opacity(0.35), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: AppColors.subtleShadow, radius: 8, y: 3)
    }
}

// MARK: - Saved Tab
struct SavedTab: View {
    @ObservedObject var vm: HomeViewModel
    @State private var savedArticles: [SavedArticle] = []
    @State private var searchText = ""
    @State private var isLoading = false

    var filtered: [SavedArticle] {
        if searchText.isEmpty { return savedArticles }
        return savedArticles.filter {
            $0.title.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                if isLoading {
                    LoadingView()
                } else if savedArticles.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "bookmark.slash")
                            .font(.system(size: 40))
                            .foregroundColor(AppColors.secondary.opacity(0.35))
                        Text("No saved articles yet")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(AppColors.textSecondary)
                        Text("Tap the bookmark icon on any article")
                            .font(.system(size: 13))
                            .foregroundColor(AppColors.textSecondary)
                    }
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 0) {
                            SearchBar(text: $searchText)
                                .padding(.horizontal, AppColors.standardPadding)
                                .padding(.bottom, AppColors.compactPadding)

                            LazyVStack(spacing: 0) {
                                ForEach(filtered) { saved in
                                    SavedArticleRow(article: saved)
                                        .padding(.horizontal, AppColors.standardPadding)
                                    Divider()
                                        .background(AppColors.secondary.opacity(0.2))
                                        .padding(.horizontal, AppColors.standardPadding)
                                }
                            }
                        }
                        .padding(.top, 4)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Text("Saved")
                        .font(.custom("Georgia-Bold", size: 22))
                        .foregroundColor(AppColors.textPrimary)
                }
            }
            .task { await loadSaved() }
        }
    }

    private func loadSaved() async {
        isLoading = true
        savedArticles = (try? await SupabaseManager.shared.fetchSavedArticles()) ?? []
        isLoading = false
    }
}

// MARK: - Saved Article Row
struct SavedArticleRow: View {
    let article: SavedArticle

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
        HStack(spacing: 12) {
            ZStack {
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
                                .frame(height: 68)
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
            }
            .frame(width: 68, height: 68)
            .clipShape(RoundedRectangle(cornerRadius: AppColors.standardCornerRadius))

            VStack(alignment: .leading, spacing: 4) {
                if let cat = article.category {
                    Text(cat.uppercased())
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(AppColors.primary)
                        .tracking(0.7)
                }
                Text(article.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(2)

                Image(systemName: "bookmark.fill")
                    .font(.system(size: 11))
                    .foregroundColor(AppColors.primary)
            }
            Spacer()
        }
        .padding(.vertical, 12)
    }
}

// MARK: - Profile Tab
struct ProfileTab: View {
    @State private var userName = ""
    @State private var userEmail = ""
    @State private var showSignOutAlert = false
    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {

                        // Avatar
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [AppColors.secondary, AppColors.primary],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 80, height: 80)

                                Text(userName.prefix(1).uppercased())
                                    .font(.system(size: 32, weight: .semibold))
                                    .foregroundColor(.white)
                            }

                            Text(userName.isEmpty ? "Reader" : userName)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(AppColors.textPrimary)

                            Text(userEmail)
                                .font(.system(size: 13))
                                .foregroundColor(AppColors.textSecondary)
                        }
                        .padding(.top, 20)

                        // Settings cards
                        VStack(spacing: 1) {
                            ProfileRow(icon: "bell", label: "Notifications", hasChevron: true)
                            ProfileRow(icon: "moon", label: "Dark mode", hasChevron: true)
                            ProfileRow(icon: "lock.shield", label: "Privacy", hasChevron: true)
                            ProfileRow(icon: "questionmark.circle", label: "Help & Support", hasChevron: true)
                            ProfileRow(icon: "star", label: "Rate Layman", hasChevron: true)
                        }
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .padding(.horizontal, AppColors.standardPadding)
                        .shadow(color: AppColors.subtleShadow, radius: 8, y: 3)

                        // Sign out
                        Button {
                            showSignOutAlert = true
                        } label: {
                            HStack {
                                Image(systemName: "rectangle.portrait.and.arrow.right")
                                    .font(.system(size: 14))
                                Text("Sign out")
                                    .font(.system(size: 15, weight: .medium))
                            }
                            .foregroundColor(AppColors.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(AppColors.accent.opacity(0.35), lineWidth: 1)
                            )
                            .padding(.horizontal, AppColors.standardPadding)
                            .shadow(color: AppColors.subtleShadow, radius: 8, y: 3)
                        }

                        Spacer().frame(height: AppColors.standardPadding)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Text("Profile")
                        .font(.custom("Georgia-Bold", size: 22))
                        .foregroundColor(AppColors.textPrimary)
                }
            }
            .alert("Sign out?", isPresented: $showSignOutAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Sign out", role: .destructive) {
                    Task {
                        try? await SupabaseManager.shared.signOut()
                    }
                }
            } message: {
                Text("You'll need to log back in to read your saved articles.")
            }
            .task {
                if let user = await SupabaseManager.shared.currentUser {
                    userEmail = user.email ?? ""
                    if let email = user.email, let localPart = email.split(separator: "@").first {
                        userName = String(localPart)
                    } else {
                        userName = ""
                    }
                }
            }
        }
    }
}

// MARK: - Profile Row
struct ProfileRow: View {
    let icon: String
    let label: String
    let hasChevron: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 15))
                    .foregroundColor(AppColors.primary)
                    .frame(width: 28)

                Text(label)
                    .font(.system(size: 15))
                    .foregroundColor(AppColors.textPrimary)

                Spacer()

                if hasChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12))
                        .foregroundColor(AppColors.textSecondary)
                }
            }
            .padding(.horizontal, AppColors.compactPadding)
            .padding(.vertical, 14)
            .background(Color.white)

            Divider().padding(.leading, 58)
        }
    }
}

// MARK: - Article Detail Placeholder
// Full implementation in ArticleDetailView.swift (next screen)
//struct ArticleDetailView: View {
//    let article: Article
//
//    var body: some View {
//        ZStack {
//            Color(hex: "FFF8F2").ignoresSafeArea()
//            VStack {
//                Text(article.shortTitle)
//                    .font(.headline)
//                    .padding()
//                Text("Article detail coming next!")
//                    .foregroundColor(Color(hex: "B08060"))
//            }
//        }
//    }
//}
