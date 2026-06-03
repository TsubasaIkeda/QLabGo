import AVFoundation

/// 画面オフ・ロック中も WatchConnectivity / OSC を維持するための無音再生。
/// `UIBackgroundModes: audio` と組み合わせてプロセスのサスペンドを防ぐ。
@MainActor
final class BackgroundKeepAlive {

    static let shared = BackgroundKeepAlive()

    private(set) var isActive = false

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private var started = false

    private init() {}

    /// QLab 接続先が設定されているときに呼び出し、バックグラウンド稼働を開始する。
    func startIfNeeded() {
        let host = UserDefaults.standard.string(forKey: SettingsKey.host) ?? ""
        guard !host.isEmpty else {
            stop()
            return
        }
        guard !started else { return }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)!
            engine.attach(playerNode)
            engine.connect(playerNode, to: engine.mainMixerNode, format: format)
            engine.mainMixerNode.outputVolume = 0

            let frameCount: AVAudioFrameCount = 44_100
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
            buffer.frameLength = frameCount

            try engine.start()
            playerNode.scheduleBuffer(buffer, at: nil, options: .loops)
            playerNode.play()

            started = true
            isActive = true
        } catch {
            stop()
        }
    }

    func stop() {
        playerNode.stop()
        engine.stop()
        engine.reset()
        started = false
        isActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
