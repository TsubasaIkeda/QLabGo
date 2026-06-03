import SwiftUI
import WatchKit

/// 画面ほぼ全面に GO を表示。
/// 押下時にクリック触覚、iPhone からの ack で success/failure 触覚を返す。
/// 左上ドットで iPhone への到達可否を表示。
struct WatchGoView: View {

    @StateObject private var link = WatchConnectivityClient.shared
    @State private var phase: Phase = .idle

    enum Phase { case idle, sending, ok, fail }

    var body: some View {
        NavigationStack {
            Button(action: fire) {
                Text("GO")
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(backgroundColor)
                    .foregroundStyle(foregroundColor)
                    .clipShape(RoundedRectangle(cornerRadius: 24))
            }
            .buttonStyle(.plain)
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

    private func fire() {
        WKInterfaceDevice.current().play(.click) // 押下フィードバック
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
