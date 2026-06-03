import Foundation
import Network

/// QLab へ OSC/UDP を送信するクライアント（iPhone 側で動作）。
///
/// 設計意図:
/// - 接続（NWConnection）を永続化し送信元ポートを固定 → QLab の /connect 認証状態を保持。
/// - `.ready` 到達時にパスコードがあれば自動で `/connect` を送る。
/// - GO 送信時に接続が落ちていれば再接続を試みる（自己復帰）。
@MainActor
final class OSCClient: ObservableObject {

    enum ConnectionState: Equatable {
        case idle
        case connecting
        case ready
        case failed(String)
    }

    @Published private(set) var state: ConnectionState = .idle

    private var connection: NWConnection?
    private let queue = DispatchQueue(label: "com.quantrios.qlabgo.osc")

    private(set) var host: String = ""
    private(set) var port: UInt16 = 53000
    private var passcode: String = ""

    // MARK: - 接続管理

    /// 設定値を反映。接続先が変わった場合のみ再接続する。
    func configure(host: String, port: UInt16, passcode: String) {
        self.passcode = passcode
        if host == self.host, port == self.port, connection != nil {
            return
        }
        self.host = host
        self.port = port
        restart()
    }

    func restart() {
        connection?.cancel()
        connection = nil

        guard !host.isEmpty, let nwPort = NWEndpoint.Port(rawValue: port) else {
            state = .idle
            return
        }

        state = .connecting
        let connection = NWConnection(host: NWEndpoint.Host(host),
                                      port: nwPort,
                                      using: .udp)

        connection.stateUpdateHandler = { [weak self] newState in
            Task { @MainActor in
                guard let self else { return }
                switch newState {
                case .ready:
                    self.state = .ready
                    self.sendConnectIfNeeded()
                case .failed(let error), .waiting(let error):
                    self.state = .failed(error.localizedDescription)
                case .cancelled:
                    self.state = .idle
                default:
                    break
                }
            }
        }

        self.connection = connection
        connection.start(queue: queue)
    }

    // MARK: - 送信

    /// GO（次へ進む）を送信。落ちていれば再接続を試みる。
    func sendGo(address: String) {
        if state != .ready {
            restart()
        }
        send(OSCMessage(address))
    }

    private func sendConnectIfNeeded() {
        guard !passcode.isEmpty else { return }
        send(OSCMessage("/connect", [.string(passcode)]))
    }

    private func send(_ message: OSCMessage) {
        guard let connection else { return }
        connection.send(content: message.encoded(),
                        completion: .contentProcessed { [weak self] error in
            guard let error else { return }
            Task { @MainActor in
                self?.state = .failed(error.localizedDescription)
            }
        })
    }
}
