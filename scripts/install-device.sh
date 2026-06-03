#!/usr/bin/env bash
# 接続中の iPhone に QLabGo をビルド＆インストール（Xcode 26 + 署名が必要）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIG="${CONFIG:-Debug}"
DEVICE_ID="${DEVICE_ID:-}"

# shellcheck source=lib-device.sh
source "$(dirname "$0")/lib-device.sh"

die() {
  echo "❌ $*" >&2
  exit 1
}

# 環境チェック（厳しめ）
if ! "$ROOT/scripts/check-environment.sh"; then
  die "環境チェックに失敗しました。README の「実機インストール（iPhone 17 / iOS 26）」を参照してください。"
fi

XCODE_MAJOR="$(xcodebuild -version | head -1 | sed -E 's/Xcode ([0-9]+).*/\1/')"
if [[ "$XCODE_MAJOR" -lt 26 ]]; then
  die "Xcode 26.3 以上が必要です（現在: $(xcodebuild -version | head -1)）。Sequoia のまま developer.apple.com から Xcode 26.3 をインストールしてください。"
fi
MACOS_VER="$(sw_vers -productVersion)"
XCODE_MINOR="$(xcodebuild -version | head -1 | sed -E 's/Xcode [0-9]+\.([0-9]+).*/\1/')"
if [[ "$MACOS_VER" == 15.* ]] && [[ "${XCODE_MINOR:-0}" -ge 4 ]]; then
  die "Xcode 26.4+ は macOS Tahoe が必要です。Sequoia では Xcode 26.3 を使ってください。"
fi

if ! command -v xcodegen >/dev/null 2>&1; then
  die "xcodegen が必要です: brew install xcodegen"
fi

xcodegen generate

resolve_iphone_device_ids
[[ -n "$CORE_DEVICE_ID" ]] || die "接続中の iPhone が見つかりません。USB・信頼・デベロッパモードを確認してください。"
[[ -n "$XCODE_DEVICE_ID" ]] || die "xcodebuild 用の UDID を取得できません。Xcode → Devices で端末の準備を完了させてください。"
if xcrun devicectl list devices 2>/dev/null | grep -F "$CORE_DEVICE_ID" | grep -q "no DDI"; then
  echo "⚠️  DDI 未準備の可能性があります。Xcode → Devices で端末の準備を完了させてください。"
fi

echo "📱 デバイス: ${CORE_DEVICE_ID} (xcodebuild: ${XCODE_DEVICE_ID})"
echo "🔨 ビルド中 (${CONFIG})..."

set +e
BUILD_LOG="$(mktemp)"
xcodebuild \
  -project QLabGo.xcodeproj \
  -scheme QLabGo \
  -configuration "$CONFIG" \
  -destination "id=${XCODE_DEVICE_ID}" \
  -allowProvisioningUpdates \
  build 2>&1 | tee "$BUILD_LOG"
STATUS=${PIPESTATUS[0]}
set -e

if [[ $STATUS -ne 0 ]]; then
  if grep -q "requires a development team" "$BUILD_LOG"; then
    echo
    echo "署名: cp Signing.local.xcconfig.example Signing.local.xcconfig"
    echo "      DEVELOPMENT_TEAM = あなたのTeamID を設定 → xcodegen generate"
  fi
  if grep -q "PersonalizedBundleMissingVariantError\|could not be mounted" "$BUILD_LOG"; then
    echo
    echo "DDI エラー: Xcode 26 と iOS/watchOS プラットフォームをインストールしてください。"
    echo "  xcodebuild -downloadPlatform iOS"
    echo "  xcodebuild -downloadPlatform watchOS"
  fi
  rm -f "$BUILD_LOG"
  exit "$STATUS"
fi
rm -f "$BUILD_LOG"

APP="$(find "$HOME/Library/Developer/Xcode/DerivedData" \
  -path "*/Build/Products/${CONFIG}-iphoneos/QLabGo.app" 2>/dev/null | grep -v Index.noindex | head -1)"
[[ -d "$APP" ]] || die "ビルド成果物が見つかりません。Xcode で一度ビルドするか、上記の xcodebuild ログを確認してください。"

WATCH_APP="$APP/Watch/QLabGoWatch.app"
[[ -d "$WATCH_APP" ]] || die "Watch アプリが同梱されていません。スキーム QLabGo でビルドしてください。"

echo "📲 iPhone にインストール中..."
xcrun devicectl device install app --device "$CORE_DEVICE_ID" "$APP"

echo
echo "✅ iPhone インストール完了: QLabGo"
echo "   iPhone でアプリを開き、設定 → 一般 → VPNとデバイス管理 で開発者を信頼してください。"

WATCH_DEVICE_ID="${WATCH_DEVICE_ID:-}"
if [[ -z "$WATCH_DEVICE_ID" ]]; then
  WATCH_DEVICE_ID="$(xcrun devicectl list devices 2>/dev/null | awk '
    /Watch/ && /connected/ {
      for (i=1;i<=NF;i++) if ($i ~ /^[0-9A-F-]{36}$/) { print $i; exit }
    }')"
fi

echo
if [[ -n "$WATCH_DEVICE_ID" ]]; then
  echo "⌚ Apple Watch にインストール中（DDI 準備に 30 秒ほどかかることがあります）..."
  set +e
  if xcrun devicectl device install app --device "$WATCH_DEVICE_ID" "$WATCH_APP" --timeout 120; then
    echo "✅ Watch インストール完了: QLab GO"
    echo "   Watch でもデベロッパモード ON を確認してください。"
  else
    echo "⚠️  Watch への直接インストールに失敗しました。"
    echo "   → Xcode → Devices で Watch の DDI 準備を完了"
    echo "   → iPhone の Watch アプリ → マイウォッチ → QLab GO → インストール"
    echo "   → または ./scripts/sync-watch.sh"
  fi
  set -e
else
  echo "⌚ Apple Watch が connected ではないため、iPhone 経由でインストールしてください:"
  echo "   1. Watch でデベロッパモード ON"
  echo "   2. iPhone の Watch アプリ → マイウォッチ → QLab GO → インストール"
  echo "   3. ./scripts/check-watch.sh で接続状態を確認"
fi
