import SwiftUI
import BackgroundTasks

@main
struct SambayangReminderApp: App {
    private let viewModel: HomeViewModel
    @Environment(\.scenePhase) private var scenePhase

    private static let refreshTaskIdentifier = "com.ben.adhanprayerreminder.refresh"

    init() {
        let vm = HomeViewModel()
        self.viewModel = vm
        Self.registerBackgroundRefresh(viewModel: vm)
    }

    var body: some Scene {
        WindowGroup {
            HomeView(viewModel: viewModel)
                .task {
                    await viewModel.start()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        Task { await viewModel.onAppBecameActive() }
                    case .background:
                        Self.scheduleBackgroundRefresh()
                    default:
                        break
                    }
                }
        }
    }

    private static func registerBackgroundRefresh(viewModel: HomeViewModel) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.refreshTaskIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            Self.scheduleBackgroundRefresh()
            let work = Task { @MainActor in
                await viewModel.onAppBecameActive()
                refreshTask.setTaskCompleted(success: true)
            }
            refreshTask.expirationHandler = {
                work.cancel()
            }
        }
    }

    private static func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 6 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }
}
