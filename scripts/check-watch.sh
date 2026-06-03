#!/usr/bin/env bash
# Apple Watch 同梱インストールの前提を確認
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "=== Apple Watch インストール確認 ==="
echo

# iPhone
IPHONE_LINE="$(xcrun devicectl list devices 2>/dev/null | awk '/iPhone/ && /connected/ {print; exit}' || true)"
if [[ -n "$IPHONE_LINE" ]]; then
  echo "✅ iPhone 接続: $IPHONE_LINE"
else
  echo "❌ iPhone が connected 状態ではありません。USB 接続・信頼・デベロッパモードを確認。"
fi

# Watch
WATCH_LINE="$(xcrun devicectl list devices 2>/dev/null | awk '/Watch/ {print; exit}' || true)"
if [[ -z "$WATCH_LINE" ]]; then
  echo "❌ Apple Watch が見つかりません。iPhone とペアリングされているか確認。"
elif echo "$WATCH_LINE" | grep -q "connected"; then
  echo "✅ Apple Watch 接続: $WATCH_LINE"
elif echo "$WATCH_LINE" | grep -q "no DDI"; then
  echo "❌ Apple Watch は connected ですが DDI（Developer Disk Image）未準備です。"
  echo "   → Xcode を開く → Window → Devices and Simulators → Watch の準備完了まで待つ"
  echo "   → xcodebuild -downloadPlatform watchOS"
  echo "   → Watch でもデベロッパモード ON（設定 → プライバシーとセキュリティ）"
elif echo "$WATCH_LINE" | grep -q "connecting"; then
  echo "⚠️  Apple Watch は connecting 中です。Watch を iPhone 近くに置き、ロック解除して待ってください。"
  echo "   Xcode → Window → Devices and Simulators で Watch が connected になるまで待つ。"
else
  echo "⚠️  Apple Watch: $WATCH_LINE"
fi

# 署名
if [[ -f Signing.local.xcconfig ]] && grep -qE '^DEVELOPMENT_TEAM = [A-Z0-9]{10}' Signing.local.xcconfig; then
  echo "✅ DEVELOPMENT_TEAM 設定済み (Signing.local.xcconfig)"
elif grep -qE 'DEVELOPMENT_TEAM = [A-Z0-9]{10}' QLabGo.xcodeproj/project.pbxproj 2>/dev/null; then
  echo "✅ DEVELOPMENT_TEAM 設定済み (Xcode プロジェクト)"
else
  echo "❌ DEVELOPMENT_TEAM 未設定。iPhone / Watch 両方の署名に必要です。"
  echo "   cp Signing.local.xcconfig.example Signing.local.xcconfig"
fi

# 同梱確認（Xcode で直近ビルドがあれば。Index.noindex はビルド成果物ではない）
APP="$(find "$HOME/Library/Developer/Xcode/DerivedData" \
  -path '*/Build/Products/Debug-iphoneos/QLabGo.app' 2>/dev/null | grep -v Index.noindex | head -1)"
if [[ -d "$APP/Watch/QLabGoWatch.app" ]]; then
  echo "✅ iOS アプリに Watch 同梱: $APP/Watch/QLabGoWatch.app"
else
  echo "⚠️  同梱 Watch アプリ未確認。Xcode で QLabGo を実機向けにビルド（Run ▶）後に再確認。"
fi

# Watch の UDID がプロビジョニングに含まれているか（インストールエラーの典型原因）
# 接続中の Apple Watch を自動検出して本体 UDID を引く
WATCH_DEVICE_ID="$(xcrun devicectl list devices 2>/dev/null | awk '
  /Watch/ && /connected/ {
    for (i=1;i<=NF;i++) if ($i ~ /^[0-9A-F-]{36}$/) { print $i; exit }
  }')"
WATCH_UDID=""
if [[ -n "$WATCH_DEVICE_ID" ]]; then
  WATCH_UDID="$(xcrun devicectl device info details --device "$WATCH_DEVICE_ID" 2>/dev/null | awk -F': ' '/udid:/ {print $2; exit}' || true)"
fi
if [[ -z "$WATCH_UDID" ]]; then
  WATCH_UDID="$(xcrun xctrace list devices 2>/dev/null | awk '/Watch/ {print $NF; exit}' | tr -d '()')"
fi
PROV="$APP/Watch/QLabGoWatch.app/embedded.mobileprovision"
if [[ -n "$WATCH_UDID" && -f "$PROV" ]]; then
  if security cms -D -i "$PROV" 2>/dev/null | grep -q "$WATCH_UDID"; then
    echo "✅ Watch プロビジョニングに Watch 本体の UDID が含まれています"
  else
    echo "❌ Watch プロビジョニングに Watch の UDID がありません（インストールエラーの主因になりやすい）"
    echo "   Watch UDID: $WATCH_UDID"
    echo "   → Xcode で iPhone + Watch を connected にし、QLabGo を Run (▶) してプロファイルを再生成"
  fi
elif [[ -n "$WATCH_UDID" ]]; then
  echo "⚠️  プロビジョニング未確認（先に Xcode でビルドしてください）"
fi

echo
echo "--- インストール手順（重要）---"
echo "1. スキームは QLabGoWatch ではなく **QLabGo** を選ぶ"
echo "2. 実行先は **iPhone**（Watch 単体ではない）"
echo "3. Xcode で Run (▶) する（Watch への転送は Xcode 経由が確実）"
echo "4. iPhone の **Watch アプリ** → **マイウォッチ** → **QLab GO** → **インストール**"
echo "5. Apple Watch でも **デベロッパモード** を ON（設定 → プライバシーとセキュリティ）"
echo "6. 初回は iPhone / Watch 両方ロック解除、Watch は充電器付近が安定"
