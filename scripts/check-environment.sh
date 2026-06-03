#!/usr/bin/env bash
# 実機インストール前の環境チェック（終了コード 0 = OK）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

ERR=0

warn() { echo "⚠️  $*"; }
fail() { echo "❌ $*"; ERR=1; }
ok()   { echo "✅ $*"; }

echo "=== QLabGo 実機インストール環境チェック ==="
echo

# macOS
MACOS_VER="$(sw_vers -productVersion)"
echo "macOS: ${MACOS_VER}"
# Sequoia 15.6+ で Xcode 26.3 まで利用可（Tahoe へのアップグレードは不要）
if ! awk -v v="$MACOS_VER" 'BEGIN {
  split(v,a,"."); major=a[1]+0; minor=a[2]+0; patch=a[3]+0;
  ok = (major > 15) || (major == 15 && minor >= 6);
  exit(ok ? 0 : 1)
}'; then
  fail "macOS 15.6 (Sequoia) 以上が必要です。ソフトウェアアップデートで 15.7.x へ更新してください。"
else
  ok "macOS バージョンは Sequoia 15.6+ です（Tahoe へのアップグレードは不要）。"
fi

# Xcode
if ! xcodebuild -version &>/dev/null; then
  fail "Xcode が見つかりません。App Store から Xcode をインストールしてください。"
else
  XCODE_VER="$(xcodebuild -version | head -1)"
  XCODE_BUILD="$(xcodebuild -version | tail -1)"
  XCODE_MAJOR="$(echo "$XCODE_VER" | sed -E 's/Xcode ([0-9]+).*/\1/')"
  echo "${XCODE_VER} (${XCODE_BUILD})"
  echo "xcode-select: $(xcode-select -p)"
  if [[ "$XCODE_MAJOR" -lt 26 ]]; then
    fail "Xcode 26 未満です。iPhone 17 Pro (iOS 26) では Developer Disk Image の variant が一致せずインストールできません。"
    echo "   → macOS Sequoia のまま Xcode 26.3 を入れてください（Tahoe 不要）:"
    echo "      https://developer.apple.com/download/all/ で「Xcode 26.3」を検索してインストール"
    echo "      ※ App Store の最新版 (26.4+) は macOS Tahoe が必要な場合があります"
  else
    XCODE_MINOR="$(echo "$XCODE_VER" | sed -E 's/Xcode [0-9]+\.([0-9]+).*/\1/')"
    if [[ "$MACOS_VER" == 15.* ]] && [[ "${XCODE_MINOR:-0}" -ge 4 ]]; then
      warn "Xcode 26.4+ は macOS Tahoe が必要です。Sequoia では Xcode 26.3 を使ってください。"
    else
      ok "Xcode 26 は iOS 26 実機向けとして利用可能です。"
    fi
  fi
fi

# 署名
if [[ -f Signing.local.xcconfig ]] && grep -qE '^DEVELOPMENT_TEAM = [A-Z0-9]{10}' Signing.local.xcconfig 2>/dev/null; then
  ok "Signing.local.xcconfig に DEVELOPMENT_TEAM が設定されています。"
elif grep -qE 'DEVELOPMENT_TEAM = [A-Z0-9]{10}' Config/Signing.xcconfig 2>/dev/null; then
  ok "DEVELOPMENT_TEAM が設定されています。"
else
  fail "DEVELOPMENT_TEAM 未設定です。"
  echo "   → cp Signing.local.xcconfig.example Signing.local.xcconfig"
  echo "   → Team ID を記入して xcodegen generate"
fi

# 接続デバイス
echo
echo "--- 接続デバイス ---"
if ! xcrun devicectl list devices &>/dev/null; then
  fail "devicectl が使えません。Xcode Command Line Tools を確認してください。"
else
  DEVICES="$(xcrun devicectl list devices 2>/dev/null | tail -n +2 || true)"
  if [[ -z "${DEVICES// }" ]]; then
    fail "接続された実機がありません。USB 接続・ロック解除・「信頼」を確認してください。"
  else
    echo "$DEVICES"
    if echo "$DEVICES" | grep -q "no DDI"; then
      fail "Developer Disk Image (DDI) がマウントされていません。"
      echo "   → Xcode 26 インストール後: Xcode を開く → Window → Devices and Simulators"
      echo "   → iPhone でデベロッパモード ON、初回準備が終わるまで 5〜10 分待つ"
      echo "   → xcodebuild -downloadPlatform iOS"
    elif echo "$DEVICES" | grep -q "connected"; then
      ok "実機が認識されています（DDI 準備済みの可能性あり）。"
    fi
  fi
fi

# xcodegen
if command -v xcodegen >/dev/null 2>&1; then
  ok "xcodegen: $(xcodegen --version 2>/dev/null || echo installed)"
else
  warn "xcodegen 未インストール（brew install xcodegen）"
fi

echo
if [[ $ERR -eq 0 ]]; then
  echo "=== 結果: インストール可能な状態です ==="
  echo "次: ./scripts/install-device.sh"
else
  echo "=== 結果: 上記を解消してから ./scripts/install-device.sh を実行してください ==="
fi

exit $ERR
