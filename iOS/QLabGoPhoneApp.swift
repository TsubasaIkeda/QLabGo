import SwiftUI

@main
struct QLabGoPhoneApp: App {

    init() {
        UserDefaults.standard.register(defaults: [
            SettingsKey.port: 53000,
            SettingsKey.address: "/go"
            // SettingsKey.host: "192.168.1.20",  // ← 固定運用なら初期値を設定
        ])
        // 起動直後に WCSession をアクティベートし、Watch からの GO を受けられる状態にする。
        let phone = PhoneConnectivity.shared
        phone.applyConfig()
        BackgroundKeepAlive.shared.startIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            PhoneView()
        }
    }
}
