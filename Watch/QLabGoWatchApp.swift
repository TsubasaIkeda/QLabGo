import SwiftUI

@main
struct QLabGoWatchApp: App {

    init() {
        // 起動直後に WCSession をアクティベートしておく。
        _ = WatchConnectivityClient.shared
    }

    var body: some Scene {
        WindowGroup {
            WatchGoView()
        }
    }
}
