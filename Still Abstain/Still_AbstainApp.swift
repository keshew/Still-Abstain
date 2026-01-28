

import SwiftUI


@main
struct AntiHabitApp: App {
    @StateObject private var vm = ChallengesViewModel()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(vm)
        }
    }
}
