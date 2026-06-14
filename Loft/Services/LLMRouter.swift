import Foundation
import AppKit

/// Opens an LLM web UI pre-filled with a prompt, or copies the prompt to the clipboard.
enum LLMRouter {
    enum Service: String, CaseIterable, Identifiable {
        case chatGPT
        case claude

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .chatGPT: return "ChatGPT"
            case .claude: return "Claude"
            }
        }

        func url(for prompt: String) -> URL? {
            // RFC 3986: spaces become %20 in query strings; newlines become %0A.
            let allowed = CharacterSet.urlQueryAllowed
            guard let encoded = prompt.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
            switch self {
            case .chatGPT:
                return URL(string: "https://chatgpt.com/?q=\(encoded)")
            case .claude:
                return URL(string: "https://claude.ai/new?q=\(encoded)")
            }
        }
    }

    static func open(_ service: Service, prompt: String) {
        guard let url = service.url(for: prompt) else { return }
        NSWorkspace.shared.open(url)
    }

    static func copyToClipboard(_ prompt: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(prompt, forType: .string)
    }
}
