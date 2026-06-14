import SwiftUI
import AppKit

/// First-run welcome + Full Disk Access request.
/// Polls FDA status while visible; auto-advances when the user grants permission in System Settings.
struct OnboardingView: View {
    let onSkip: () -> Void
    let onGranted: () -> Void

    private let pollTimer = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            WarmBackground()
            content
                .padding(48)
                .frame(maxWidth: 580)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onReceive(pollTimer) { _ in checkFDA() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            checkFDA()
        }
    }

    private var content: some View {
        VStack(spacing: 30) {
            hero
            explanation
            actions
        }
    }

    // MARK: - Hero

    private var hero: some View {
        VStack(spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Theme.primaryGradient)
                    .frame(width: 88, height: 88)
                    .shadow(color: Theme.spring.opacity(0.45), radius: 28, x: 0, y: 14)
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.30), lineWidth: 1)
                    .frame(width: 88, height: 88)
                Image(systemName: "externaldrive.badge.checkmark")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(Color.black.opacity(0.78))
            }
            VStack(spacing: 6) {
                Text("Welcome to Loft")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                Text("Let’s show you what’s on your disk.")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    // MARK: - Explanation

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Loft can answer “where did all my disk space go?” — including the “System Data” that macOS doesn’t reveal. To do that, it needs **Full Disk Access**.")
                .font(.system(size: 13.5))
                .foregroundStyle(Theme.textPrimary.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 10) {
                stepRow(number: "1", text: "Click **Open System Settings** below.")
                stepRow(number: "2", text: "Find Loft in the list and toggle it **on**.")
                stepRow(number: "3", text: "Switch back here — Loft continues on its own.")
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.springPale.opacity(0.5))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Theme.spring.opacity(0.30), lineWidth: 1)
            )
        }
    }

    private func stepRow(number: String, text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.primaryGradient)
                    .frame(width: 22, height: 22)
                    .shadow(color: Theme.spring.opacity(0.45), radius: 6, x: 0, y: 2)
                Text(number)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.black.opacity(0.80))
            }
            Text(.init(text))
                .font(.system(size: 13))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Actions

    private var actions: some View {
        VStack(spacing: 14) {
            Button {
                PermissionChecker.openSystemSettings()
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Open System Settings")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(Color.black.opacity(0.85))
                .padding(.horizontal, 26)
                .padding(.vertical, 14)
                .background(
                    Capsule().fill(Theme.primaryGradient)
                        .shadow(color: Theme.spring.opacity(0.5), radius: 22, x: 0, y: 10)
                )
            }
            .buttonStyle(.plain)

            HStack(spacing: 6) {
                Image(systemName: "arrow.right.circle")
                    .font(.system(size: 11))
                Button(action: onSkip) {
                    Text("Skip for now — Loft will scan with less detail")
                        .font(.system(size: 12.5))
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(Theme.textTertiary)
        }
    }

    private func checkFDA() {
        if PermissionChecker.hasFullDiskAccess() {
            onGranted()
        }
    }
}

#Preview {
    OnboardingView(onSkip: {}, onGranted: {})
        .frame(width: 720, height: 640)
}
