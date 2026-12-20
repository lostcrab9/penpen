import SwiftUI

@main
struct PenPenApp: App {
    @StateObject private var controller = SessionController.shared

    init() {
        PenPenTheme.configureSystemAppearance()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(controller)
                .onOpenURL { url in
                    controller.handleIncomingURL(url)
                }
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $controller.activeTab) {
            NavigationStack {
                RecordView()
            }
            .tabItem {
                Label("喷喷", systemImage: "waveform")
            }
            .tag(0)

            NavigationStack {
                HistoryView()
            }
            .tabItem {
                Label("历史", systemImage: "clock")
            }
            .tag(1)

            NavigationStack {
                VocabView()
            }
            .tabItem {
                Label("词表", systemImage: "text.book.closed")
            }
            .tag(2)

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("设置", systemImage: "gearshape")
            }
            .tag(3)
        }
        .tint(PenPenTheme.primary)
        .onAppear {
            controller.autoArmPiPStandbyIfPossible()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                controller.autoArmPiPStandbyIfPossible()
            }
        }
    }
}
