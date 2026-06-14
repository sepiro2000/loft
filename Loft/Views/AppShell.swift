import SwiftUI

/// Top-level shell: sidebar (modules) + main content area.
/// Currently only the Storage module is implemented; the sidebar is laid out
/// to accept future dev-tool modules without restructuring.
struct AppShell: View {
    @ObservedObject var vm: StorageViewModel
    @State private var selectedModule: Module = .storage

    enum Module: String, CaseIterable, Hashable {
        case storage
    }

    var body: some View {
        ZStack {
            WarmBackground()
            HStack(spacing: 0) {
                Sidebar(selection: $selectedModule)
                Divider()
                    .overlay(Theme.borderWarmSubtle)
                content
            }
        }
        .preferredColorScheme(.light)
    }

    @ViewBuilder
    private var content: some View {
        switch selectedModule {
        case .storage:
            NavigationStack {
                DashboardView(vm: vm)
                    .navigationDestination(for: StorageCategory.self) { cat in
                        CategoryDetailView(category: cat, vm: vm)
                    }
                    .navigationDestination(for: DirectoryDestination.self) { dest in
                        DirectoryBrowserView(directoryURL: dest.url, category: dest.category, vm: vm)
                    }
            }
            .tint(Theme.verdant)
        }
    }
}

// MARK: - Sidebar

private struct Sidebar: View {
    @Binding var selection: AppShell.Module

    var body: some View {
        VStack(spacing: 0) {
            BrandMark()
                .padding(.top, 24)
                .padding(.bottom, 28)

            VStack(spacing: 6) {
                ModuleIcon(
                    systemName: "externaldrive",
                    isActive: selection == .storage,
                    gradient: Theme.primaryGradient,
                    label: "Storage",
                    onTap: { selection = .storage }
                )
                ComingSoonRail()
                    .padding(.top, 8)
            }

            Spacer()

            ModuleIcon(
                systemName: "gearshape",
                isActive: false,
                gradient: nil,
                label: "Settings",
                onTap: {}
            )
            .opacity(0.55)
            .padding(.bottom, 18)
        }
        .frame(width: 76)
        .background(
            Theme.sidebarMaterial
                .ignoresSafeArea(edges: .vertical)
        )
    }
}

private struct BrandMark: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Theme.primaryGradient)
                .frame(width: 34, height: 34)
                .shadow(color: Theme.amber.opacity(0.45), radius: 12, x: 0, y: 4)
            Text("L")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(Color.black.opacity(0.75))
        }
    }
}

private struct ModuleIcon: View {
    let systemName: String
    let isActive: Bool
    let gradient: LinearGradient?
    let label: String
    let onTap: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: onTap) {
            ZStack {
                if isActive, let gradient {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(gradient)
                        .frame(width: 46, height: 46)
                        .shadow(color: Theme.amber.opacity(0.45), radius: 14, x: 0, y: 6)
                } else {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(isHovered ? Theme.surfaceWarmHi.opacity(0.6) : Color.clear)
                        .frame(width: 46, height: 46)
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .strokeBorder(Theme.borderWarmSubtle.opacity(isHovered ? 0.8 : 0.45), lineWidth: 1)
                        )
                }
                Image(systemName: systemName)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(isActive ? Color.black.opacity(0.78) : Theme.textSecondary)
            }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(label)
        .animation(.easeOut(duration: 0.18), value: isHovered)
        .animation(.easeOut(duration: 0.24), value: isActive)
    }
}

/// Dim placeholder dots hinting at future modules — communicates "this is an all-in-one shell".
private struct ComingSoonRail: View {
    var body: some View {
        VStack(spacing: 10) {
            ForEach(0..<3, id: \.self) { _ in
                Circle()
                    .fill(Theme.borderWarmSubtle.opacity(0.45))
                    .frame(width: 5, height: 5)
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 2)
        .help("More dev tools coming")
    }
}

#Preview {
    AppShell(vm: StorageViewModel())
        .frame(width: 1100, height: 700)
}
