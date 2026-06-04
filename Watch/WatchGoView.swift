import SwiftUI
import WatchKit

/// 画面ほぼ全面に GO を表示。
/// 誤動作防止のため長押しで送信。押し始めにクリック触覚、
/// 送信成立時に notification 触覚、iPhone からの ack で success/failure 触覚を返す。
/// 長押し中は下からのプログレスバーで進捗を表示する。
/// 左上ドットで iPhone への到達可否を表示。
struct WatchGoView: View {

    @StateObject private var link = WatchConnectivityClient.shared
    @State private var phase: Phase = .idle
    @State private var isHolding = false
    @State private var holdProgress: CGFloat = 0

    enum Phase { case idle, sending, ok, fail }

    /// 送信が成立するまでに必要な長押し時間（秒）
    private let holdDuration = 0.3

    var body: some View {
        NavigationStack {
            ZStack {
                Text(phase == .idle ? "GO" : labelText)
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(
                        ZStack(alignment: .bottom) {
                            backgroundColor
                            GeometryReader { geo in
                                Color.black.opacity(0.18)
                                    .frame(height: geo.size.height * holdProgress)
                                    .frame(maxHeight: .infinity, alignment: .bottom)
                            }
                        }
                    )
                    .foregroundStyle(foregroundColor)
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                    .scaleEffect(isHolding ? 0.95 : 1.0)
                    .animation(.easeOut(duration: 0.12), value: isHolding)
            }
            .contentShape(RoundedRectangle(cornerRadius: 24))
            .onLongPressGesture(minimumDuration: holdDuration, maximumDistance: 60) {
                fire()
            } onPressingChanged: { pressing in
                handlePressing(pressing)
            }
            .navigationTitle("")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Circle()
                        .fill(link.reachable ? Color.green : Color.gray)
                        .frame(width: 10, height: 10)
                        .accessibilityLabel(link.reachable ? "iPhone 到達可能" : "iPhone 未到達")
                }
            }
        }
    }

    private var backgroundColor: Color {
        switch phase {
        case .idle:    return .green
        case .sending: return .white
        case .ok:      return .green
        case .fail:    return .red
        }
    }

    private var foregroundColor: Color {
        switch phase {
        case .sending: return .green
        case .fail:    return .white
        default:       return .black
        }
    }

    /// 状態に応じた表示テキスト（idle 時は呼び出し側で "GO" を表示）
    private var labelText: String {
        switch phase {
        case .sending: return "…"
        case .ok:      return "OK"
        case .fail:    return "NG"
        case .idle:    return "GO"
        }
    }

    /// 長押しの押下状態に応じて触覚・進捗を更新する。
    private func handlePressing(_ pressing: Bool) {
        isHolding = pressing
        if pressing {
            WKInterfaceDevice.current().play(.click) // 押し始めフィードバック
            withAnimation(.linear(duration: holdDuration)) { holdProgress = 1 }
        } else {
            // 途中で離した／送信完了でリセット
            withAnimation(.easeOut(duration: 0.15)) { holdProgress = 0 }
        }
    }

    /// 長押しが成立した瞬間に送信。送信成立フィードバックを返す。
    private func fire() {
        WKInterfaceDevice.current().play(.notification) // 送信フィードバック
        phase = .sending

        link.sendGo { ok in
            phase = ok ? .ok : .fail
            WKInterfaceDevice.current().play(ok ? .success : .failure)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                phase = .idle
            }
        }
    }
}

#Preview {
    WatchGoView()
}
