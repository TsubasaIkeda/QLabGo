# 実機 ID 解決（source 専用）
# devicectl は Core Device UUID、xcodebuild は UDID（例: 00008150-…）を使う。

_device_udid_from_core() {
  local core_id="$1"
  xcrun devicectl device info details --device "$core_id" 2>/dev/null \
    | awk -F': ' '/udid:/ { gsub(/^[[:space:]]+/, "", $2); print $2; exit }'
}

# 接続中の iPhone を探し、CORE_DEVICE_ID / XCODE_DEVICE_ID を export する。
# 既に DEVICE_ID または IPHONE_ID があればそれを優先する。
resolve_iphone_device_ids() {
  CORE_DEVICE_ID="${DEVICE_ID:-${IPHONE_ID:-}}"
  if [[ -z "$CORE_DEVICE_ID" ]]; then
    CORE_DEVICE_ID="$(xcrun devicectl list devices 2>/dev/null | awk '
      /connected/ && !/no DDI/ && $0 !~ /Simulator/ && $0 !~ /Watch/ {
        for (i = 1; i <= NF; i++)
          if ($i ~ /^[0-9A-F-]{36}$/) { print $i; exit }
      }')"
  fi
  if [[ -z "$CORE_DEVICE_ID" ]]; then
    CORE_DEVICE_ID="$(xcrun devicectl list devices 2>/dev/null | awk '
      /connected/ && $0 !~ /Simulator/ && $0 !~ /Watch/ {
        for (i = 1; i <= NF; i++)
          if ($i ~ /^[0-9A-F-]{36}$/) { print $i; exit }
      }')"
  fi

  XCODE_DEVICE_ID="$(_device_udid_from_core "$CORE_DEVICE_ID")"
  if [[ -z "$XCODE_DEVICE_ID" && "$CORE_DEVICE_ID" =~ ^[0-9]{8}-[0-9A-F]{16}$ ]]; then
    XCODE_DEVICE_ID="$CORE_DEVICE_ID"
    local resolved_core
    resolved_core="$(xcrun devicectl device info details --device "$CORE_DEVICE_ID" 2>/dev/null \
      | awk -F': ' '/^[[:space:]]*• identifier:/ { gsub(/^[[:space:]]+/, "", $2); print $2; exit }')"
    [[ -n "$resolved_core" ]] && CORE_DEVICE_ID="$resolved_core"
  fi

  export CORE_DEVICE_ID XCODE_DEVICE_ID
}
