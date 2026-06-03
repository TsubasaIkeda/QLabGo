import Foundation

/// AppStorage / UserDefaults のキー定義（接続先設定は iPhone 側が保持）。
enum SettingsKey {
    static let host     = "qlab.host"
    static let port     = "qlab.port"
    static let address  = "qlab.address"
    static let passcode = "qlab.passcode"
}
