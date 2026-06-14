import SwiftUI

struct ContentView: View {
    @StateObject private var vm = StorageViewModel()
    @State private var fdaGranted: Bool = PermissionChecker.hasFullDiskAccess()
    @AppStorage("onboardingDismissed") private var onboardingDismissed: Bool = false

    private var showOnboarding: Bool {
        !fdaGranted && !onboardingDismissed
    }

    var body: some View {
        Group {
            if showOnboarding {
                OnboardingView(
                    onSkip: { onboardingDismissed = true },
                    onGranted: {
                        fdaGranted = true
                    }
                )
                .transition(.opacity)
            } else {
                AppShell(vm: vm)
                    .transition(.opacity)
                    .onAppear { vm.startScan() }
            }
        }
        .animation(.easeInOut(duration: 0.35), value: showOnboarding)
    }
}

#Preview { ContentView() }
