import Foundation

/// Watch ⇄ iPhone 間でやり取りするメッセージのキー定義。
/// iOS / watchOS 両ターゲットに追加して共有する。
enum WatchCommand {
    /// メッセージ種別を入れるキー
    static let key = "cmd"
    /// GO（次へ進む）
    static let go = "go"
}

enum WatchReply {
    /// iPhone が QLab へ OSC を送出できたか（Bool）。
    /// true = iPhone・QLab 間の UDP 接続が ready で送出した。
    static let ack = "ack"
}
