import Foundation
import Combine
import UIKit
import WatchConnectivity

/// iPhone 側のブリッジ。
/// Watch からの GO を WatchConnectivity で受信し、OSCClient で QLab へ送出。
/// 送出可否（QLab 接続が ready か）を ack として Watch へ返す。
@MainActor
final class PhoneConnectivity: NSObject, ObservableObject {

    static let shared = PhoneConnectivity()

    let osc = OSCClient()

    /// Watch が到達可能か
    @Published var watchReachable = false
    /// QLab との OSC 接続状態（PhoneView 表示用にミラー）
    @Published var oscState: OSCClient.ConnectionState = .idle
    /// 最後に GO を送出した時刻
    @Published var lastGoAt: Date?

    private override init() {
        super.init()

        // OSCClient の状態を再パブリッシュ（ネストした ObservableObject は自動伝播しないため）
        osc.$state
            .receive(on: RunLoop.main)
            .assign(to: &$oscState)

        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    /// UserDefaults の設定を OSCClient に反映。
    func applyConfig() {
        let defaults = UserDefaults.standard
        let host = defaults.string(forKey: SettingsKey.host) ?? ""
        let storedPort = defaults.integer(forKey: SettingsKey.port)
        let port = storedPort == 0 ? 53000 : storedPort
        let passcode = defaults.string(forKey: SettingsKey.passcode) ?? ""
        osc.configure(host: host, port: UInt16(clamping: port), passcode: passcode)
        BackgroundKeepAlive.shared.startIfNeeded()
    }
}

extension PhoneConnectivity: WCSessionDelegate {

    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        Task { @MainActor in self.watchReachable = session.isReachable }
    }

    // iOS では以下2メソッドの実装が必須。
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        WCSession.default.activate() // 再アクティベート
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in self.watchReachable = session.isReachable }
    }

    /// Watch からの GO を受信して OSC を送出し、ack を返す。
    nonisolated func session(_ session: WCSession,
                             didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        let isGo = (message[WatchCommand.key] as? String) == WatchCommand.go
        var bgTask = UIBackgroundTaskIdentifier.invalid
        bgTask = UIApplication.shared.beginBackgroundTask {
            if bgTask != .invalid {
                UIApplication.shared.endBackgroundTask(bgTask)
                bgTask = .invalid
            }
        }
        Task { @MainActor in
            defer {
                if bgTask != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTask)
                }
            }
            guard isGo else {
                replyHandler([WatchReply.ack: false])
                return
            }
            BackgroundKeepAlive.shared.startIfNeeded()
            let address = UserDefaults.standard.string(forKey: SettingsKey.address) ?? "/go"
            self.osc.sendGo(address: address)       // 落ちていれば内部で復帰送信
            self.lastGoAt = Date()
            // QLab 接続が ready なら成功扱い。connecting/failed は false（Watch 側で警告表示）。
            replyHandler([WatchReply.ack: self.osc.state == .ready])
        }
    }
}
