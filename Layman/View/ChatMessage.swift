//
//  ChatMessage.swift
//  Layman
//
//  Created by Abhinav Kumar on 23/04/26.
//


import SwiftUI
import Foundation
import Combine
// MARK: - Chat Message Model
struct ChatMessage: Identifiable {
    let id = UUID()
    let text: String
    let isUser: Bool
    let timestamp = Date()
}

// MARK: - Ask Layman View Model
@MainActor
class AskLaymanViewModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var inputText = ""
    @Published var isTyping = false
    @Published var suggestions: [String] = []

    let article: Article

    init(article: Article) {
        self.article = article
        // Initial greeting
        messages.append(ChatMessage(
            text: "Hi, I'm Layman! 👋 Ask me anything about this article.",
            isUser: false
        ))
        Task { await loadSuggestions() }
    }

    func loadSuggestions() async {
        suggestions = await AIService.shared.generateSuggestions(for: article)
    }

    func send(text: String) async {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let userMsg = ChatMessage(text: text, isUser: true)
        messages.append(userMsg)
        inputText = ""
        isTyping = true

        // Build message history for context
        let history = messages.dropLast().map { msg -> [String: String] in
            ["role": msg.isUser ? "user" : "assistant", "content": msg.text]
        }
        var historyArray = Array(history)
        historyArray.append(["role": "user", "content": text])

        let articleContext = "\(article.title). \(article.description ?? "")"
        let reply = await AIService.shared.chat(
            messages: historyArray,
            articleContext: articleContext
        )

        isTyping = false
        messages.append(ChatMessage(text: reply, isUser: false))
    }
}

// MARK: - Ask Layman View
struct AskLaymanView: View {
    let article: Article
    @StateObject private var vm: AskLaymanViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var inputFocused: Bool

    init(article: Article) {
        self.article = article
        _vm = StateObject(wrappedValue: AskLaymanViewModel(article: article))
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // HEADER
                ChatHeader(
                    articleTitle: article.shortTitle,
                    onDismiss: { dismiss() }
                )

                // MESSAGES
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 12) {
                            ForEach(vm.messages) { message in
                                ChatBubble(message: message)
                                    .id(message.id)
                            }

                            // Typing indicator
                            if vm.isTyping {
                                TypingIndicator()
                                    .id("typing")
                            }

                            // Suggestion chips (shown only at start)
                            if vm.messages.count <= 1 && !vm.suggestions.isEmpty {
                                SuggestionChips(suggestions: vm.suggestions) { suggestion in
                                    Task { await vm.send(text: suggestion) }
                                }
                                .id("chips")
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                    }
                    .onChange(of: vm.messages.count) { _, _ in
                        withAnimation {
                            proxy.scrollTo(vm.messages.last?.id, anchor: .bottom)
                        }
                    }
                    .onChange(of: vm.isTyping) { _, _ in
                        withAnimation {
                            proxy.scrollTo("typing", anchor: .bottom)
                        }
                    }
                }

                // INPUT BAR
                ChatInputBar(
                    text: $vm.inputText,
                    isFocused: $inputFocused,
                    isLoading: vm.isTyping
                ) {
                    Task { await vm.send(text: vm.inputText) }
                }
            }
        }
        .onTapGesture { inputFocused = false }
    }
}

// MARK: - Chat Header
struct ChatHeader: View {
    let articleTitle: String
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                // Bot avatar
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [AppColors.primary, AppColors.secondary, AppColors.accent],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 38, height: 38)
                    Image(systemName: "questionmark.bubble.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Ask Layman")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(AppColors.textPrimary)
                    Text("About this article")
                        .font(.system(size: 11))
                        .foregroundColor(AppColors.textSecondary)
                        .lineLimit(1)
                }

                Spacer()

                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(AppColors.textSecondary)
                        .padding(9)
                        .background(AppColors.secondary.opacity(0.14))
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            // Article context strip
            HStack(spacing: 6) {
                Image(systemName: "newspaper")
                    .font(.system(size: 10))
                    .foregroundColor(AppColors.primary)
                Text(articleTitle)
                    .font(.system(size: 11))
                    .foregroundColor(AppColors.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
            .padding(.top, 2)

            Divider()
                .background(AppColors.secondary.opacity(0.2))
        }
        .background(Color.white)
    }
}

// MARK: - Chat Bubble
struct ChatBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if message.isUser {
                Spacer(minLength: 60)
                Text(message.text)
                    .font(.system(size: 14))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        LinearGradient(
                                    colors: [AppColors.primary, AppColors.secondary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(
                        RoundedCorner(radius: 16, corners: [.topLeft, .topRight, .bottomLeft])
                    )
            } else {
                // Bot avatar
                ZStack {
                    Circle()
                        .fill(AppColors.accent.opacity(0.18))
                        .frame(width: 28, height: 28)
                    Image(systemName: "questionmark.bubble.fill")
                        .font(.system(size: 12))
                        .foregroundColor(AppColors.primary)
                }

                Text(message.text)
                    .font(.system(size: 14))
                    .foregroundColor(AppColors.textPrimary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.white)
                    .overlay(
                        RoundedCorner(radius: 16, corners: [.topLeft, .topRight, .bottomRight])
                            .stroke(AppColors.secondary.opacity(0.25), lineWidth: 1)
                    )
                    .clipShape(
                        RoundedCorner(radius: 16, corners: [.topLeft, .topRight, .bottomRight])
                    )

                Spacer(minLength: 60)
            }
        }
        .transition(.move(edge: message.isUser ? .trailing : .leading).combined(with: .opacity))
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: message.id)
    }
}

// MARK: - Typing Indicator
struct TypingIndicator: View {
    @State private var dot1 = false
    @State private var dot2 = false
    @State private var dot3 = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ZStack {
                Circle()
                    .fill(AppColors.accent.opacity(0.18))
                    .frame(width: 28, height: 28)
                Image(systemName: "questionmark.bubble.fill")
                    .font(.system(size: 12))
                    .foregroundColor(AppColors.primary)
            }

            HStack(spacing: 4) {
                ForEach([(dot1, 0.0), (dot2, 0.15), (dot3, 0.3)], id: \.1) { isUp, delay in
                    Circle()
                        .fill(AppColors.textSecondary.opacity(0.7))
                        .frame(width: 6, height: 6)
                        .offset(y: isUp ? -4 : 0)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color.white)
            .clipShape(
                RoundedCorner(radius: 16, corners: [.topLeft, .topRight, .bottomRight])
            )

            Spacer(minLength: 60)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.4).repeatForever().delay(0.0)) { dot1.toggle() }
            withAnimation(.easeInOut(duration: 0.4).repeatForever().delay(0.15)) { dot2.toggle() }
            withAnimation(.easeInOut(duration: 0.4).repeatForever().delay(0.3)) { dot3.toggle() }
        }
    }
}

// MARK: - Suggestion Chips
struct SuggestionChips: View {
    let suggestions: [String]
    let onTap: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Try asking:")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(AppColors.textSecondary)

            FlowLayout(spacing: 8) {
                ForEach(suggestions, id: \.self) { suggestion in
                    Button {
                        onTap(suggestion)
                    } label: {
                        Text(suggestion)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(AppColors.primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(AppColors.accent.opacity(0.16))
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(AppColors.accent.opacity(0.35), lineWidth: 1)
                            )
                            .shadow(color: AppColors.subtleShadow, radius: 8, y: 3)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Chat Input Bar
struct ChatInputBar: View {
    @Binding var text: String
    @FocusState.Binding var isFocused: Bool
    let isLoading: Bool
    let onSend: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Divider().background(AppColors.secondary.opacity(0.25))

            HStack(spacing: 10) {
                // Microphone (placeholder)
                Button {
                    let impact = UIImpactFeedbackGenerator(style: .light)
                    impact.impactOccurred()
                } label: {
                    Image(systemName: "mic")
                        .font(.system(size: 16))
                        .foregroundColor(AppColors.textSecondary)
                        .padding(10)
                        .background(AppColors.secondary.opacity(0.14))
                        .clipShape(Circle())
                }

                // Text input
                TextField("Type your question...", text: $text, axis: .vertical)
                    .font(.system(size: 14))
                    .lineLimit(4)
                    .focused($isFocused)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(
                                isFocused ? AppColors.accent : AppColors.secondary.opacity(0.25),
                                lineWidth: 1.5
                            )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .onSubmit { if !isLoading { onSend() } }

                // Send button
                Button(action: onSend) {
                    Image(systemName: isLoading ? "ellipsis" : "arrow.up")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(10)
                        .background(
                            text.trimmingCharacters(in: .whitespaces).isEmpty || isLoading
                                ? AppColors.secondary.opacity(0.5)
                                : AppColors.primary
                        )
                        .clipShape(Circle())
                        .shadow(color: AppColors.primary.opacity(0.2), radius: 8, y: 3)
                }
                .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty || isLoading)
                .animation(.easeInOut(duration: 0.2), value: text.isEmpty)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(AppColors.background)
        }
    }
}

// MARK: - Flow Layout (for chips)
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = computeRows(proposal: proposal, subviews: subviews)
        let height = rows.map { $0.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0 }
            .reduce(0) { $0 + $1 + spacing } - spacing
        return CGSize(width: proposal.width ?? 0, height: max(height, 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = computeRows(proposal: proposal, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX
            let rowHeight = row.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
            for subview in row {
                let size = subview.sizeThatFits(.unspecified)
                subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += rowHeight + spacing
        }
    }

    private func computeRows(proposal: ProposedViewSize, subviews: Subviews) -> [[LayoutSubview]] {
        var rows: [[LayoutSubview]] = [[]]
        var x: CGFloat = 0
        let maxWidth = proposal.width ?? 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth && !rows[rows.endIndex - 1].isEmpty {
                rows.append([])
                x = 0
            }
            rows[rows.endIndex - 1].append(subview)
            x += size.width + spacing
        }
        return rows
    }
}

// MARK: - Rounded Corner Shape
struct RoundedCorner: Shape {
    var radius: CGFloat
    var corners: UIRectCorner

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}
