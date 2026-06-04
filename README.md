# QLab GO（Apple Watch → iPhone 中継版 / 本番運用向け）

Apple Watch の GO ボタンを iPhone 経由で QLab に届ける、ボタン1つのショーコントローラ。
本番の信頼性を優先し、OSC 送信は Wi-Fi の安定した iPhone が担当する。個人利用・非リリース前提。

## 経路
```
Apple Watch ──WatchConnectivity(sendMessage/ack)──▶ iPhone ──OSC/UDP:53000──▶ QLab(/go)
```

## ファイルとターゲット所属
| ファイル | ターゲット |
|---|---|
| `Shared/WatchCommands.swift` | iOS + watchOS（両方） |
| `iOS/QLabGoPhoneApp.swift` | iOS |
| `iOS/PhoneView.swift` | iOS |
| `iOS/PhoneConnectivity.swift` | iOS |
| `iOS/OSCClient.swift` | iOS |
| `iOS/OSCMessage.swift` | iOS |
| `iOS/SettingsKey.swift` | iOS |
| `iOS/BackgroundKeepAlive.swift` | iOS |
| `iOS/Info.plist` | iOS（`UIBackgroundModes` 等） |
| `Watch/QLabGoWatchApp.swift` | watchOS |
| `Watch/WatchGoView.swift` | watchOS |
| `Watch/WatchConnectivityClient.swift` | watchOS |

> `WatchCommands.swift` のみ両ターゲットにチェックを入れて共有する。

## 動作要件
- iOS 17 / watchOS 10 以上（`onChange` 新シグネチャ・`topBarLeading` を使用）
- iPhone と QLab Mac が**同一 Wi-Fi**
- QLab 待受: UDP 53000、GO: `/go`

## プロジェクト構成（XcodeGen）
ソースは README 上の表どおり `iOS/`・`Watch/`・`Shared/` に配置済み。Xcode プロジェクトは [XcodeGen](https://github.com/yonaskolb/XcodeGen) の `project.yml` から生成する。

> **生成物の `QLabGo.xcodeproj` はリポジトリに含めていません**（構成元は `project.yml`）。clone 後にまず生成してください。

```bash
brew install xcodegen   # 未インストール時
xcodegen generate       # QLabGo.xcodeproj を生成
```

## Xcode でビルド
1. `QLabGo.xcodeproj` を開く（`project.yml` を変更したら `xcodegen generate`）。
2. スキーム **QLabGo**、実行先に **iPhone**（またはシミュレータ）を選び **Run (▶)**。
3. Watch 単体ではなく、**iPhone 向けビルドに Watch が同梱**される構成です。

> 実機インストールには開発チームの設定が必要（下記）。

## 実機インストール（iPhone 17 / iOS 26）

**現状の Mac（Xcode 16.4）では iPhone 17 Pro（iOS 26.5）にインストールできません。**  
`PersonalizedBundleMissingVariantError` は Xcode の DDI に端末用 variant が無いためです。

### 必要な環境（Tahoe へ上げなくてよい）

| 項目 | 要件 |
|------|------|
| 実機 | iPhone 17 Pro / **iOS 26.x** |
| Mac | **macOS Sequoia 15.6 以上**（いまの 15.7.x のままで可。**Tahoe 不要**） |
| Xcode | **26.3 推奨**（Sequoia 対応の最終版。App Store の 26.4+ は Tahoe 必須のため注意） |
| 署名 | Apple ID（Personal Team） |

> Xcode 26.3 の入手: [developer.apple.com/download](https://developer.apple.com/download/all/) で「Xcode 26.3」を検索して `.xip` をインストール。複数 Xcode がある場合は `sudo xcode-select -s /Applications/Xcode_26.3.app/Contents/Developer` のようにパスを合わせる。

### 手順（一度だけ）

1. **macOS Sequoia を最新に**（設定 → 一般 → ソフトウェアアップデート → **15.7.x**。Tahoe 26 には上げない）
2. **Xcode 26.3** をインストール（上記ダウンロードページ。16.4 と併存可）
3. ターミナル:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
xcodebuild -version    # Xcode 26.3.x であること（26.4+ だと Tahoe が必要な場合あり）
xcodebuild -downloadPlatform iOS
xcodebuild -downloadPlatform watchOS
```

4. **署名**（未設定の場合）:

```bash
cp Signing.local.xcconfig.example Signing.local.xcconfig
# DEVELOPMENT_TEAM = 10文字のTeam ID を記入
xcodegen generate
```

5. **iPhone**: デベロッパモード ON、USB で接続・信頼
6. **Xcode** を一度開き、Window → Devices and Simulators で端末の「Preparing」が終わるまで待つ
7. インストール:

```bash
./scripts/check-environment.sh   # 事前確認
./scripts/install-device.sh      # ビルド＆実機へインストール
```

または Xcode で `QLabGo.xcodeproj` を開き、実機を選んで **Run (▶)**。

`./scripts/install-device.sh` は iPhone のあと、接続中の Watch へ **QLabGoWatch.app を直接インストール** します（DDI 準備に数十秒かかることがあります）。

## iPhone は入ったが Watch だけ入らない

iPhone に QLab GO が入っていても、Watch は **別途** インストールが必要です。

### まず試す（順番どおり）

1. **Apple Watch でデベロッパモード ON**（必須）  
   Watch: **設定 → プライバシーとセキュリティ → デベロッパモード** → ON（再起動あり）

2. **Watch 同梱ビルドを iPhone に入れ直す**
   ```bash
   ./scripts/sync-watch.sh
   ```

3. **iPhone の Watch アプリ** → **マイウォッチ** → 下へスクロール → **QLab GO** → **インストール**

4. 一覧に **QLab GO が出ない**場合  
   - iPhone で **QLab GO を一度起動**  
   - 1〜2 分待って Watch アプリを開き直す  
   - まだ出なければ Xcode で **QLabGo** スキーム・**iPhone** 実行先のまま **Run (▶)**

5. **Mac から Watch へ直接入れたい**場合  
   Xcode → **Window → Devices and Simulators** で Watch が **connected** になっている必要があります（`available (paired)` だけでは不十分なことがあります）。Watch を iPhone 近くでロック解除し、充電しながら待つ。

### 「表示はあるがインストールでエラー」のとき

**原因の多くは、Watch 本体が開発用プロビジョニングに未登録**（iPhone だけ登録されている）ことです。

1. iPhone を USB 接続、Watch はペアリング済みのまま iPhone の近くに置く  
2. **Xcode → Window → Devices and Simulators** で Watch（自分の Apple Watch 名）が **connected** になるまで待つ  
3. ターゲット **QLabGo** / **QLabGoWatch** とも **Signing → Automatically manage signing** + **同じ Team**  
4. スキーム **QLabGo**・実行先 **iPhone** で **Run (▶)**（Watch の UDID がプロファイルに追加される）  
5. iPhone から **QLab GO を削除** → 手順 4 をもう一度 → Watch アプリから **インストール** を再試行  

```bash
./scripts/check-watch.sh
```

`Watch プロビジョニングに Watch の UDID がありません` と出たら、手順 2〜4 が未完了です。

**iOS 26.5 / watchOS 26.5** では OS 側の不具合（インストール時ソケットタイムアウト）の報告もあります。上記でも直らない場合は、Watch が **connected** の状態で Xcode から **Run (▶)** し、Watch へ直接デプロイを試してください。

## Apple Watch にインストールできないとき

Watch アプリは **単体では入れません**。iPhone アプリ（`QLabGo.app`）の中に同梱され、**iPhone 経由**で Watch に転送されます。

### 正しいインストール方法

1. Xcode でスキーム **`QLabGo`**（`QLabGoWatch` ではない）を選ぶ
2. 実行先は **接続した iPhone**（Watch 単体を選ばない）
3. **Run (▶)** — Xcode が iPhone へ入れたあと、ペアリング済み Watch へ転送する
4. 転送されない場合: iPhone の **Watch** アプリ → **マイウォッチ** → 下の方 **QLab GO** → **インストール**

### よくある原因

| 症状 | 対処 |
|------|------|
| Watch が `connected (no DDI)` | `xcodebuild -downloadPlatform watchOS`、Xcode → Devices で Watch の準備完了まで待つ。Watch でもデベロッパモード ON |
| Watch が `connecting` のまま | Watch を iPhone 近く・ロック解除・充電。Xcode → Devices で **connected** になるまで待つ |
| `QLabGoWatch` スキームで Run した | **`QLabGo` スキーム + iPhone** に変更 |
| iPhone だけ入る | Watch アプリから手動インストール。Watch 側も **デベロッパモード ON** |
| 署名エラー | **QLabGo** と **QLabGoWatch** 両方に同じ **Team**（`Signing.local.xcconfig`） |
| 7日で消えた | Personal Team の期限。Xcode から再 Run |

確認コマンド:

```bash
./scripts/check-watch.sh
```

## 実機インストール（署名）

`QLabGoWatch` を含め両ターゲットに **Development Team** が必要です。

### 方法 A（推奨・XcodeGen と両立）

1. Team ID を確認: **Xcode → Settings → Accounts** → Apple ID → Team の **10文字 ID**
2. 次を実行:

```bash
cp Signing.local.xcconfig.example Signing.local.xcconfig
# Signing.local.xcconfig を開き DEVELOPMENT_TEAM = あなたのTeamID に書き換え
xcodegen generate
```

3. `open QLabGo.xcodeproj` → 実機を選んで **Run (▶)**

### 方法 B（Xcode の UI のみ）

1. `QLabGo.xcodeproj` を開く
2. ターゲット **QLabGo** と **QLabGoWatch** の両方で **Signing & Capabilities → Team** に自分の Apple ID（Personal Team）を選択
3. `project.yml` を変更したあと `xcodegen generate` すると UI の設定は上書きされるため、永続化するなら方法 A を使う

## Xcode セットアップ（手動で作り直す場合）
1. 新規プロジェクト → **iOS → App**（Swift / SwiftUI）。自動生成の `ContentView` を削除し `iOS/` の各ファイルを追加。
2. **File → New → Target → Watch App**（"Watch App for iOS App" / 既存 iOS アプリに紐づく方）を追加。
   - これで Watch と iPhone がペアリングされ、WatchConnectivity が成立する。
   - 自動生成された Watch 側 `ContentView`/`〜App` を削除し `Watch/` の各ファイルを追加。
3. `Shared/WatchCommands.swift` を**両ターゲット**に追加（File Inspector の Target Membership 両方チェック）。
4. **iOS ターゲットの Info に追加**（`project.yml` / XcodeGen で生成済み）:
   - `NSLocalNetworkUsageDescription` = `QLab を操作するためローカルネットワークを使用します`
   - `UIBackgroundModes` = `audio`（画面オフ時も Watch / OSC を維持する無音再生）
   - ※ Watch ターゲットは UDP 送信しないため不要。
5. 個人利用なので Signing は自分の Apple ID（Personal Team）でよい。Bundle ID は任意。
6. iPhone と Apple Watch（実機）にそれぞれインストール。

## QLab 側
- Workspace Settings → Network(v5)/OSC Access(v4) で外部 OSC を許可。
- パスコード設定時は iPhone アプリの「パスコード」に入力（接続時に `/connect` を自動送信）。
  - **要確認**: `/connect` の引数仕様はバージョン差があり得るため、Workspace Status → Logs で受信を確認のうえ調整。

## 使い方
1. iPhone アプリで QLab Mac の IP を入力（ポート/アドレスは既定で可）。
2. 「QLab 接続」が**緑（接続済み）**、Watch 側の左上ドットが**緑（iPhone 到達可能）**を確認。
3. Watch の **GO** を**長押し**（約 0.3 秒）。タップだけでは送信されず、誤動作を防ぐ。
   - 押し始め: クリック触覚。背景が下から満ちる**プログレスバー**と縮小演出で進捗を表示。
   - 長押し成立で送信: **notification 触覚**（「送った」ことが手に伝わる）。
   - iPhone が QLab へ送出成功: **success 触覚 + 緑「OK」**。
   - 失敗（iPhone 未到達 / QLab 未接続）: **failure 触覚 + 赤「NG」**。→ 現場で即検知できる。
   - 途中で指を離すと送信されず、プログレスがリセットされる。

> 長押し時間は `Watch/WatchGoView.swift` の `holdDuration`（秒）で調整できる。

## 本番運用ルール（重要）
- QLab の **IP を設定して一度アプリを起動**すれば、無音のバックグラウンド再生により**画面オフ・ロック中も GO を受け付け**ます（`UIBackgroundModes: audio`）。
- iPhone は Wi-Fi 接続のまま卓付近に置く。アプリを一度起動したあと、ホーム画面やロック画面にしても構いません。
- 開演前に、**画面をロックした状態**で空 GO（または安全なキュー）を試し、**ack 触覚が success** になることを確認。
- 低電力モードやアプリのバックグラウンド更新オフでは不安定になることがあるため、本番中はオフを推奨。

## 設計判断（なぜこの構成か）
- **送信主体を iPhone に**: Apple Watch の Wi-Fi は省電力で切れやすく、本番のクリティカルな送出に不向き。Wi-Fi が安定する iPhone に OSC を担わせ、Watch は最小ペイロードの GO のみ送る。
- **ack 往復**: 「押した」だけでなく「iPhone が受けて QLab へ送出できた」を触覚で返し、無反応事故を即検知。
- **直接 UDP フォールバックは不採用**: iPhone 未到達時は Watch の Wi-Fi も卓ネットに繋がる保証が薄く、複雑性に見合う効果が限定的。運用ルール + ack 可視化で担保する。

## 拡張余地
- 二重化が必要なら、Watch 側にも `OSCClient`/`OSCMessage` を持たせ、`applicationContext` で IP/port を同期して
  「iPhone 未到達時のみ Watch 直送」フォールバックを追加できる（要・現場ネット構成の検証）。
- 複数キューリストや Panic ボタンを足す場合は `WatchCommand` を拡張し、iPhone 側で対応 OSC を送出。

## ライセンス
[Apache License 2.0](LICENSE) で公開しています。
