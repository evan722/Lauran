import SwiftUI

struct ChatLogView: View {
    let messages: [ChatMessage]

    var body: some View {
        LauranCard {
            VStack(alignment: .leading, spacing: LauranTheme.itemSpacing) {
                LauranSectionHeading(title: "Conversation")

                if messages.isEmpty {
                    Text("Your questions and Lauren's answers will show here.")
                        .font(LauranTheme.bodyFont)
                        .foregroundStyle(LauranTheme.textSecondary)
                        .accessibilityLabel("No conversation yet.")
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: LauranTheme.itemSpacing) {
                            ForEach(messages) { message in
                                ChatMessageRow(message: message)
                            }
                        }
                    }
                    .frame(minHeight: 220, maxHeight: 360)
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

private struct ChatMessageRow: View {
    let message: ChatMessage

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(message.role == .user ? "You" : "Lauren")
                    .font(LauranTheme.bodyBoldFont)
                    .foregroundStyle(message.role == .user ? LauranTheme.primary : LauranTheme.text)
                Spacer()
                if message.isSafetyAlert {
                    Text("Safety")
                        .font(LauranTheme.captionFont)
                        .foregroundStyle(LauranTheme.error)
                } else if message.usedVision {
                    Text("Vision")
                        .font(LauranTheme.captionFont)
                        .foregroundStyle(LauranTheme.primary)
                }
                Text(message.timestamp.formatted(date: .omitted, time: .shortened))
                    .font(LauranTheme.captionFont)
                    .foregroundStyle(LauranTheme.textSecondary)
            }

            Text(message.text)
                .font(LauranTheme.bodyFont)
                .foregroundStyle(LauranTheme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LauranTheme.background)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(LauranTheme.border, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(message.accessibilityDescription)
    }
}
