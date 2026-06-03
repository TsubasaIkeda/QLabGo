import SwiftUI

/// iPhone 側のメイン画面。接続先設定と状態監視を行う。
/// 本番中はこの画面を開いたままにして OSC 接続を維持する運用。
struct PhoneView: View {

    @StateObject private var phone = PhoneConnectivity.shared

    @AppStorage(SettingsKey.host)     private var host = ""
    @AppStorage(SettingsKey.port)     private var port = 53000
    @AppStorage(SettingsKey.address)  private var goAddress = "/go"
    @AppStorage(SettingsKey.passcode) private var passcode = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("QLab Mac") {
                    TextField("IP アドレス", text: $host)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    TextField("ポート", value: $port, format: .number)
                        .keyboardType(.numberPad)
                }

                Section("OSC") {
                    TextField("GO アドレス", text: $goAddress)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    TextField("パスコード（任意）", text: $passcode)
                }

                Section("状態") {
                    LabeledContent("QLab 接続") {
                        Label(qlabStatusText, systemImage: "circle.fill")
                            .foregroundStyle(qlabStatusColor)
                            .labelStyle(.titleAndIcon)
                    }
                    LabeledContent("Apple Watch") {
                        Text(phone.watchReachable ? "到達可能" : "未到達")
                            .foregroundStyle(phone.watchReachable ? .green : .secondary)
                    }
                    LabeledContent("スリープ対策") {
                        Text(BackgroundKeepAlive.shared.isActive ? "有効" : "未設定")
                            .foregroundStyle(BackgroundKeepAlive.shared.isActive ? .green : .secondary)
                    }
                    if let lastGoAt = phone.lastGoAt {
                        LabeledContent("最終 GO", value: lastGoAt.formatted(date: .omitted, time: .standard))
                    }
                }

                Section {
                    Text("""
                    IP を設定すると無音再生でスリープ中も Watch からの GO を受け付けます。\
                    iPhone は Wi-Fi 接続のまま卓付近に置いてください。\
                    QLab 側 Workspace Settings → Network(v5)/OSC でアクセスを許可し、\
                    iPhone と QLab Mac を同一 Wi-Fi に接続します。
                    """)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("QLab GO")
        }
        .onAppear { phone.applyConfig() }
        .onChange(of: host)     { _, _ in phone.applyConfig() }
        .onChange(of: port)     { _, _ in phone.applyConfig() }
        .onChange(of: passcode) { _, _ in phone.applyConfig() }
    }

    private var qlabStatusText: String {
        switch phone.oscState {
        case .ready:      return "接続済み"
        case .connecting: return "接続中"
        case .idle:       return "未接続"
        case .failed:     return "失敗"
        }
    }

    private var qlabStatusColor: Color {
        switch phone.oscState {
        case .ready:      return .green
        case .connecting: return .yellow
        case .idle:       return .gray
        case .failed:     return .red
        }
    }
}

#Preview {
    PhoneView()
}
