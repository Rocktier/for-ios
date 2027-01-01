#!/usr/bin/env bash
#
# 在 CI 上找到「Xcode 自己承认的手表目的地」，再用它跑 Watch 截图走查。
#
# 为什么要绕这一圈：macos-26 镜像里 `simctl` 建的手表能开机、能配对（`list devices`
# 显示 Booted / avail=true），但 `xcodebuild -showdestinations -scheme DeeplogWatch`
# 只给两条 placeholder、一台具体设备都不列，于是 `-destination …id=` 与 `name=`
# 都红在 "no available devices matched"。这说明卡在 Xcode 的设备枚举而不是建表；
# 镜像里装了十几个 Xcode，逐台问一遍比猜哪台的平台注册是对的便宜得多。
#
# 用法：run-ci-watchshots.sh（读 GITHUB_ENV 里的 WATCH_UDID / WATCH_DEVICE_NAME）
#
# 失败时把控制实验（同一 Xcode 看 iOS scheme 能不能列具体设备）和 devicectl 的
# 手表视图一起打出来，下一棒才能分清是平台注册、scheme 过滤还是设备本身的问题。
set -uo pipefail
cd "$(dirname "$0")/.."

PROJECT=Deeplog.xcodeproj
SCHEME=DeeplogWatch
IOS_SCHEME=DeeplogApp
LOG=/tmp/xcodebuild-watchshots.log
: > "$LOG"

watch_ids() {  # 指定 Xcode 实际列出的具体手表 id（placeholder 不算）
  DEVELOPER_DIR="$1" xcodebuild -showdestinations -project "$PROJECT" -scheme "$SCHEME" 2>&1 \
    | grep -E "platform:watchOS Simulator, id=" | grep -v placeholder \
    | sed -E 's/.*id:([0-9A-F-]{36}).*/\1/' | sort -u
}

CURRENT=$(xcode-select -p)
XCODES=("$CURRENT")
# 镜像里装了十几个 Xcode，逐台问一次约 25 秒；按版本倒序只探前 5 台兜底。
while IFS= read -r xc; do
  [ "$xc" != "$CURRENT" ] && XCODES+=("$xc")
done < <(ls -d /Applications/Xcode*.app/Contents/Developer 2>/dev/null | sort -Vr | head -6)

echo "== 控制实验：同一 Xcode 对 iOS scheme 能列出几台具体模拟器 =="
iOS_COUNT=$(DEVELOPER_DIR="$CURRENT" xcodebuild -showdestinations -project "$PROJECT" -scheme "$IOS_SCHEME" 2>&1 \
  | grep -E "platform:iOS Simulator, id=" | grep -cv placeholder)
echo "ios_concrete_destinations=$iOS_COUNT"

echo "== devicectl 眼里的配对设备 =="
xcrun devicectl list devices 2>&1 | grep -iE "watch|hostname" | head -8 || echo "(devicectl 无输出)"

CHOSEN=""
IDS=""
for xc in "${XCODES[@]}"; do
  CAND=$(watch_ids "$xc")
  n=$(printf '%s' "$CAND" | grep -c . || true)
  echo "probe $xc watch_concrete_destinations=$n"
  if [ "$n" -gt 0 ]; then
    CHOSEN="$xc"
    IDS="$CAND"
    break
  fi
done

if [ -z "$CHOSEN" ]; then
  echo "ERROR: 没有一台 Xcode 列出具体手表目的地；先看上面的 iOS 对照与 devicectl 输出" >&2
  xcodebuild -showdestinations -project "$PROJECT" -scheme "$SCHEME" 2>&1 | tail -12 >&2
  xcrun simctl list devices -j | jq -r '
    .devices | to_entries[] | .value[] | select(.name | test("Apple Watch"))
    | "simctl watch \(.name) udid=\(.udid) avail=\(.isAvailable) state=\(.state)"' | head -12 >&2
  exit 1
fi
echo "chosen DEVELOPER_DIR=$CHOSEN"

# 脚本建的那台优先（机型可控），其余按 Xcode 列出的顺序兜底
ORDER=""
if [ -n "${WATCH_UDID:-}" ]; then
  ORDER="$WATCH_UDID
$IDS"
else
  ORDER="$IDS"
fi

status=1
# 每轮 xcodebuild 要解析包，几分钟一趟，最多试 3 台设备就收手
attempts=0
while IFS= read -r udid; do
  [ -z "$udid" ] && continue
  if [ "$attempts" -ge 3 ]; then
    echo "已达到 3 台设备的试跑上限，停在这里" >&2
    break
  fi
  attempts=$((attempts + 1))
  name=$(xcrun simctl list devices -j | jq -r --arg u "$udid" '
    .devices | to_entries[] | .value[] | select(.udid == $u) | .name' | head -1)
  echo "== xcodebuild test destination id=$udid name=$name"
  rm -rf WatchShots.xcresult
  if DEVELOPER_DIR="$CHOSEN" TEST_RUNNER_SCREENSHOTS_DIR=$PWD/watchshots \
     xcodebuild test \
       -project "$PROJECT" \
       -scheme "$SCHEME" \
       -destination "platform=watchOS Simulator,id=$udid" \
       -only-testing:DeeplogWatchUITests/WatchShotUITests \
       -resultBundlePath WatchShots.xcresult \
       2>&1 | tee -a "$LOG" | tail -60; then
    status=0
    break
  fi
done <<< "$(printf '%s\n' "$ORDER" | grep -v '^$' | awk '!seen[$0]++')"

if [ "$status" -ne 0 ] && [ -n "${WATCH_DEVICE_NAME:-}" ]; then
  echo "== 兜底：按机型名再试一次 destination name=$WATCH_DEVICE_NAME"
  rm -rf WatchShots.xcresult
  DEVELOPER_DIR="$CHOSEN" TEST_RUNNER_SCREENSHOTS_DIR=$PWD/watchshots \
    xcodebuild test \
      -project "$PROJECT" \
      -scheme "$SCHEME" \
      -destination "platform=watchOS Simulator,name=$WATCH_DEVICE_NAME" \
      -only-testing:DeeplogWatchUITests/WatchShotUITests \
      -resultBundlePath WatchShots.xcresult \
      2>&1 | tee -a "$LOG" | tail -60 || status=1
fi

exit $status
