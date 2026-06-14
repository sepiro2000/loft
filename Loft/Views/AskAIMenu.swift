import SwiftUI

/// Drop-in "Ask AI" control — pops a menu with copy / open-in options that all use the supplied prompt.
struct AskAIMenu: View {
    let prompt: String
    let tint: Color
    let style: Style

    @State private var isCopied = false

    enum Style {
        case pill   // labelled button for headers
        case icon   // compact circle for inline use
    }

    var body: some View {
        Menu {
            Button {
                LLMRouter.copyToClipboard(prompt)
                triggerCopiedFeedback()
            } label: {
                Label(isCopied ? "Copied!" : "Copy prompt to clipboard",
                      systemImage: isCopied ? "checkmark" : "doc.on.clipboard")
            }
            Divider()
            ForEach(LLMRouter.Service.allCases) { service in
                Button {
                    LLMRouter.open(service, prompt: prompt)
                } label: {
                    Label("Open in \(service.displayName)", systemImage: "arrow.up.right.square")
                }
            }
        } label: {
            label
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Ask an AI assistant about this — generates a prompt with full context.")
    }

    @ViewBuilder
    private var label: some View {
        switch style {
        case .pill:
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 11, weight: .bold))
                Text("Ask AI")
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(Capsule().fill(tint.opacity(0.12)))
            .overlay(Capsule().strokeBorder(tint.opacity(0.40), lineWidth: 0.8))
        case .icon:
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 26, height: 26)
                .background(Circle().fill(tint.opacity(0.10)))
                .overlay(Circle().strokeBorder(tint.opacity(0.40), lineWidth: 0.7))
        }
    }

    private func triggerCopiedFeedback() {
        isCopied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            isCopied = false
        }
    }
}
