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
  # simctl 的 JSON 字段是 identifier（bundleIdentifier 只存在于 -v 输出里），
  # 选错键名会得到空串，看起来像「镜像没装 watchOS 平台」。
  xcrun simctl list runtimes -j 2>/dev/null | jq -r '
    [ (.runtimes // [])[]
      | select(((.identifier // "") + (.bundleIdentifier // "")) | test("watchOS"; "i"))
      | select(.isAvailable != false) ]
    | sort_by(.version) | last | .identifier // empty
  '
}

RUNTIME_ID=$(list_watch_runtimes || true)
if [ -z "$RUNTIME_ID" ]; then
  # 退路：纯文本行格式固定为「watchOS x.y (build) - com…SimRuntime.watchOS-x-y」
  RUNTIME_ID=$(xcrun simctl list runtimes 2>/dev/null \
    | awk '/^watchOS /{id=$NF} END{print id}' || true)
fi
if [ -z "$RUNTIME_ID" ]; then
  echo "watchOS runtime 未列出，尝试下载" >&2
  xcodebuild -downloadPlatform watchOS 2>&1 | tail -20 || true
  RUNTIME_ID=$(list_watch_runtimes || true)
fi
if [ -z "$RUNTIME_ID" ]; then
  echo "ERROR: 这台 runner 上没有可用的 watchOS 模拟器 runtime" >&2
  xcrun simctl list runtimes >&2
  exit 1
fi
echo "watchOS runtime=$RUNTIME_ID"

# 一次跑就把「本机到底有哪些手表机型」摊开：截图尺寸是按机型定的，选错机型
# 只会在上传 ASC 时变成 SPEC_MISMATCH，日志里看不出来。
echo "== Apple Watch devicetypes =="
xcrun simctl list devicetypes | grep -i "Apple Watch" | head -40 || echo "(无)"

# simctl 的机型名带括号（Apple Watch Series 7 (45mm)），调用方传的是无括号写法，
# 所以比对前先剥掉非字母数字再忽略大小写匹配。
DEVICE_TYPE=$(xcrun simctl list devicetypes -j | jq -r --arg n "$WATCH_DEVICE" '
  ($n | gsub("[^A-Za-z0-9]"; "") | ascii_downcase) as $want
  | [.devicetypes[] | select(.name | test("Apple Watch"))] as $watches
  | ($watches | map(select((.name | gsub("[^A-Za-z0-9]"; "") | ascii_downcase) == $want))
     + $watches | .[0].identifier) // empty
')
DEVICE_NAME=$(xcrun simctl list devicetypes -j | jq -r --arg n "$WATCH_DEVICE" '
  ($n | gsub("[^A-Za-z0-9]"; "") | ascii_downcase) as $want
  | [.devicetypes[] | select(.name | test("Apple Watch"))] as $watches
  | ($watches | map(select((.name | gsub("[^A-Za-z0-9]"; "") | ascii_downcase) == $want))
     + $watches | .[0].name) // empty
')
if [ -z "$DEVICE_TYPE" ]; then
  echo "ERROR: 没有 Apple Watch 机型可选" >&2
  xcrun simctl list devicetypes >&2
  exit 1
fi
if [ "$(printf '%s' "$DEVICE_NAME" | tr -cd 'A-Za-z0-9' | tr 'A-Z' 'a-z')" != \
     "$(printf '%s' "$WATCH_DEVICE" | tr -cd 'A-Za-z0-9' | tr 'A-Z' 'a-z')" ]; then
  echo "WARN: 请求机型 ${WATCH_DEVICE} 不存在，改用 ${DEVICE_NAME}；416x496 的假设失效，合成前必须核对日志 px" >&2
fi
echo "watch devicetype=${DEVICE_TYPE} name=${DEVICE_NAME}"

WATCH_UDID=$(xcrun simctl list devices -j | jq -r --arg rt "$RUNTIME_ID" --arg dt "$DEVICE_TYPE" '
  (.devices[$rt] // []) | map(select(.deviceTypeIdentifier == $dt) | select(.isDeleted != true)) | .[0].udid // empty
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

PAIR_ERR=$(mktemp)
PAIR_ID=$(xcrun simctl pair "$WATCH_UDID" "$PHONE_UDID" 2>"$PAIR_ERR" || true)
if [ -z "$PAIR_ID" ]; then
  echo "pair 命令未返回值：$(head -c 400 "$PAIR_ERR")" >&2
  # 已经配过（同一 runner 复用设备）时 pair 会失败，从 pairing 列表里取现成的
  PAIR_ID=$(xcrun simctl list pairs -j | jq -r --arg w "$WATCH_UDID" '
    [ (.pairs // {}) | to_entries[] | select(.key == $w or (.value.watchUDID? == $w)) ]
    | .[0] | (.value.pairingIdentifier // .value.udid // .key) // empty
  ' 2>/dev/null || true)
fi
if [ -z "$PAIR_ID" ]; then
  echo "ERROR: 配对失败，watch 与 phone 都开不了测试" >&2
  xcrun simctl list pairs >&2 || true
  xcrun simctl list devices | grep -A3 -i "watchOS" >&2 || true
  exit 1
fi
echo "paired watch=$WATCH_UDID phone=$PHONE_UDID pairing=$PAIR_ID"

if [ -n "${GITHUB_ENV:-}" ]; then
  echo "WATCH_UDID=$WATCH_UDID" >> "$GITHUB_ENV"
  echo "PHONE_UDID=$PHONE_UDID" >> "$GITHUB_ENV"
  echo "WATCH_DEVICE_NAME=$DEVICE_NAME" >> "$GITHUB_ENV"
fi
echo "WATCH_UDID=$WATCH_UDID"
