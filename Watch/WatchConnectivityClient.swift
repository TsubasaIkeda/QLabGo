import Foundation
import WatchConnectivity

/// Watch 側のブリッジ。GO を iPhone へ送り、ack を受け取る。
@MainActor
final class WatchConnectivityClient: NSObject, ObservableObject {

    static let shared = WatchConnectivityClient()

    /// iPhone が到達可能か（GO を送れる状態か）
    @Published var reachable = false

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    /// GO を送信。結果（iPhone が QLab へ送出できたか）を completion で返す。
    /// - 到達不可・エラー時は false。
    func sendGo(completion: @escaping (Bool) -> Void) {
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else {
            completion(false)
            return
        }
        session.sendMessage(
            [WatchCommand.key: WatchCommand.go],
            replyHandler: { reply in
                let ok = (reply[WatchReply.ack] as? Bool) ?? false
                Task { @MainActor in completion(ok) }
            },
            errorHandler: { _ in
                Task { @MainActor in completion(false) }
            }
        )
    }
}

extension WatchConnectivityClient: WCSessionDelegate {
    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        Task { @MainActor in self.reachable = session.isReachable }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in self.reachable = session.isReachable }
    }
}
