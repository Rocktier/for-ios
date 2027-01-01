#!/usr/bin/env bash
#
# 为 CI 建一台 Apple Watch 模拟器并与已开机的 iPhone 配对，把 WATCH_UDID 写进 GITHUB_ENV。
#
# 为什么要配对：watchOS App 在模拟器里必须跑在「已配对」的手表上，xcodebuild 才会
# 把 UI 测试装进去跑；单开一块手表不会被 CoreSimulator 认作可用设备。
#
# 用法：scripts/prepare-ci-watch-simulator.sh <phoneUDID> [watch-device-name]
#
# 失败时先打印本机到底有哪些 watchOS runtime / devicetype——首跑最常见的红是
# runner 镜像里没装 watchOS 模拟器平台，光看 xcodebuild 的 destination 报错猜不出来。
set -euo pipefail
cd "$(dirname "$0")/.."

PHONE_UDID="${1:-}"
WATCH_DEVICE="${2:-Apple Watch Series 10 46mm}"

if [ -z "$PHONE_UDID" ]; then
  echo "ERROR: 缺少 iPhone UDID（先跑 scripts/prepare-ci-simulator.sh）" >&2
  exit 1
fi

sudo xcodebuild -runFirstLaunch >/dev/null 2>&1 || true

list_watch_runtimes() {
  xcrun simctl list runtimes -j | jq -r '
    .runtimes
    | map(select(.bundleIdentifier? // "" | test("watchOS")) | select(.isAvailable != false))
    | sort_by(.version) | last | .identifier // empty
  '
}

RUNTIME_ID=$(list_watch_runtimes || true)
if [ -z "$RUNTIME_ID" ]; then
  echo "watchOS runtime 缺失，尝试下载（可能 20 分钟以上）" >&2
  xcodebuild -downloadPlatform watchOS 2>&1 | tail -20 || true
  RUNTIME_ID=$(list_watch_runtimes || true)
fi
if [ -z "$RUNTIME_ID" ]; then
  echo "ERROR: 这台 runner 上没有可用的 watchOS 模拟器 runtime" >&2
  xcrun simctl list runtimes >&2
  exit 1
fi
echo "watchOS runtime=$RUNTIME_ID"

DEVICE_TYPE=$(xcrun simctl list devicetypes -j | jq -r --arg n "$WATCH_DEVICE" '
  [.devicetypes[] | select(.name | test("Apple Watch"))] as $watches
  | ($watches | map(select(.name == $n)) + $watches | .[0].identifier) // empty
')
if [ -z "$DEVICE_TYPE" ]; then
  echo "ERROR: 没有 Apple Watch 机型可选" >&2
  xcrun simctl list devicetypes | grep -i "Apple Watch" >&2 || xcrun simctl list devicetypes >&2
  exit 1
fi
echo "watch devicetype=$DEVICE_TYPE (preferred name=$WATCH_DEVICE)"

WATCH_UDID=$(xcrun simctl list devices available -j | jq -r --arg rt "$RUNTIME_ID" --arg dt "$DEVICE_TYPE" '
  (.devices[$rt] // []) | map(select(.identifier == $dt)) | .[0].udid // empty
')
if [ -n "$WATCH_UDID" ]; then
  echo "Reusing watch simulator UDID=$WATCH_UDID"
  xcrun simctl boot "$WATCH_UDID" 2>/dev/null || true
else
  WATCH_UDID=$(xcrun simctl create "ci-watch" "$DEVICE_TYPE" "$RUNTIME_ID")
  echo "Created watch simulator UDID=$WATCH_UDID"
fi

# 先开手机再配对：顺序反了 CoreSimulator 会把 pair 判成 invalid destination
xcrun simctl boot "$PHONE_UDID" 2>/dev/null || true
xcrun simctl boot "$WATCH_UDID" 2>/dev/null || true
xcrun simctl bootstatus "$PHONE_UDID" -b >/dev/null
xcrun simctl bootstatus "$WATCH_UDID" -b >/dev/null

PAIR_ID=$(xcrun simctl pair "$WATCH_UDID" "$PHONE_UDID" 2>/dev/null || true)
if [ -z "$PAIR_ID" ]; then
  # 已经配过（同一 runner 复用设备）时 pair 会失败，从 pairing 列表里取现成的
  PAIR_ID=$(xcrun simctl list pairs -j | jq -r --arg w "$WATCH_UDID" '
    (.pairs // {}) | to_entries | map(select(.key == $w)) | .[0].value.pairingIdentifier // empty
  ' 2>/dev/null || true)
fi
if [ -z "$PAIR_ID" ]; then
  echo "ERROR: 配对失败，watch 与 phone 都开不了测试" >&2
  xcrun simctl list pairs >&2 || true
  exit 1
fi
echo "paired watch=$WATCH_UDID phone=$PHONE_UDID pairing=$PAIR_ID"

if [ -n "${GITHUB_ENV:-}" ]; then
  echo "WATCH_UDID=$WATCH_UDID" >> "$GITHUB_ENV"
  echo "PHONE_UDID=$PHONE_UDID" >> "$GITHUB_ENV"
fi
echo "WATCH_UDID=$WATCH_UDID"
