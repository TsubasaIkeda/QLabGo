#!/usr/bin/env bash
# iPhone に Watch 同梱の QLabGo を入れ直し、Watch 側の手動インストールを促す
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

IPHONE_ID="${IPHONE_ID:-}"
DEVICE_ID="${DEVICE_ID:-}"
CONFIG="${CONFIG:-Debug}"

# shellcheck source=lib-device.sh
source "$(dirname "$0")/lib-device.sh"

die() { echo "❌ $*" >&2; exit 1; }

if ! command -v xcodegen >/dev/null 2>&1; then
  die "xcodegen が必要です"
fi

xcodegen generate

resolve_iphone_device_ids
[[ -n "$CORE_DEVICE_ID" ]] || die "接続中の iPhone が見つかりません"
[[ -n "$XCODE_DEVICE_ID" ]] || die "xcodebuild 用の UDID を取得できません"

echo "📱 iPhone: ${CORE_DEVICE_ID} (xcodebuild: ${XCODE_DEVICE_ID})"
echo "🔨 ビルド中（Watch 同梱・プロビジョニング更新）..."
echo "   ※ Watch インストールエラー対策: Xcode → Devices で Watch が connected になってから実行してください"

xcodebuild \
  -project QLabGo.xcodeproj \
  -scheme QLabGo \
  -configuration "$CONFIG" \
  -destination "id=${XCODE_DEVICE_ID}" \
  -allowProvisioningUpdates \
  -allowProvisioningDeviceRegistration \
  build

APP="$(find "$HOME/Library/Developer/Xcode/DerivedData" \
  -path "*/Build/Products/${CONFIG}-iphoneos/QLabGo.app" 2>/dev/null | grep -v Index.noindex | head -1)"
WATCH_APP="$APP/Watch/QLabGoWatch.app"
[[ -d "$WATCH_APP" ]] || die "Watch アプリが同梱されていません: ${APP}/Watch"

echo "📲 iPhone に再インストール（Watch フォルダ同梱）..."
xcrun devicectl device install app --device "$CORE_DEVICE_ID" "$APP"

WATCH_DEVICE_ID="${WATCH_DEVICE_ID:-}"
if [[ -z "$WATCH_DEVICE_ID" ]]; then
  WATCH_DEVICE_ID="$(xcrun devicectl list devices 2>/dev/null | awk '
    /Watch/ && /connected/ {
      for (i=1;i<=NF;i++) if ($i ~ /^[0-9A-F-]{36}$/) { print $i; exit }
    }')"
fi

echo
echo "✅ iPhone へのインストール完了"

if [[ -n "$WATCH_DEVICE_ID" ]]; then
  echo "⌚ Apple Watch に直接インストール中..."
  if xcrun devicectl device install app --device "$WATCH_DEVICE_ID" "$WATCH_APP" --timeout 120; then
    echo "✅ Watch へのインストール完了"
  else
    echo "⚠️  Watch 直接インストール失敗。以下を試してください:"
    echo "   1. Apple Watch で **デベロッパモード** を ON"
    echo "   2. iPhone の **Watch** アプリ → **マイウォッチ** → **QLab GO** → **インストール**"
  fi
else
  echo
  echo "⌚ Watch が connected ではないため、iPhone 上で操作してください:"
  echo "   1. Apple Watch で **デベロッパモード** を ON"
  echo "   2. iPhone の **Watch** アプリ → **マイウォッチ** → **QLab GO** → **インストール**"
fi

echo
./scripts/check-watch.sh
