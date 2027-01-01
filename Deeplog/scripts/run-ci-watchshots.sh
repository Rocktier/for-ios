#!/usr/bin/env bash
#
# Watch 截图走查的跑法：先用 `simctl` 建好的那台手表直接跑，跑不动才逐台 Xcode 探目的地。
#
# 顺序是有据的：run `53103841020` 里 `xcodebuild -showdestinations -scheme DeeplogWatch`
# 只列两条 placeholder（一台具体设备都不列），但同一趟 `-destination platform=watchOS
# Simulator,id=<新建手表>` 却正常解析、编译、跑完了 UI 测试。所以 `-showdestinations`
# 的输出不能当闸门——拿它决定跑不跑会把已经能跑的路径自己掐死。
#
# 用法：run-ci-watchshots.sh（读 GITHUB_ENV 里的 WATCH_UDID / WATCH_DEVICE_NAME）
# 探测结果只用于兜底与诊断：iOS 对照、devicectl 视图、逐台 Xcode 的手表目的地数。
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

run_test() {  # run_test <DEVELOPER_DIR> <destination>
  echo "== xcodebuild test DEVELOPER_DIR=$1 destination=$2"
  rm -rf WatchShots.xcresult
  if DEVELOPER_DIR="$1" TEST_RUNNER_SCREENSHOTS_DIR=$PWD/watchshots \
     xcodebuild test \
       -project "$PROJECT" \
       -scheme "$SCHEME" \
       -destination "$2" \
       -only-testing:DeeplogWatchUITests/WatchShotUITests \
       -resultBundlePath WatchShots.xcresult \
       2>&1 | tee -a "$LOG" | tail -60; then
    return 0
  fi
  return 1
}

status=1
if [ -n "${WATCH_UDID:-}" ]; then
  run_test "$CURRENT" "platform=watchOS Simulator,id=$WATCH_UDID" && status=0
fi

if [ "$status" -ne 0 ]; then
  echo "== 首选目的地没跑成，开始诊断 + 兜底 =="
  echo "-- 控制实验：同一 Xcode 对 iOS scheme 能列出几台具体模拟器 --"
  iOS_COUNT=$(DEVELOPER_DIR="$CURRENT" xcodebuild -showdestinations -project "$PROJECT" -scheme "$IOS_SCHEME" 2>&1 \
    | grep -E "platform:iOS Simulator, id=" | grep -cv placeholder || true)
  echo "ios_concrete_destinations=$iOS_COUNT"
  echo "-- devicectl 眼里的配对设备 --"
  xcrun devicectl list devices 2>&1 | grep -iE "watch|hostname" | head -8 || echo "(devicectl 无输出)"
  echo "-- simctl 眼里的手表 --"
  xcrun simctl list devices -j | jq -r '
    .devices | to_entries[] | .value[] | select(.name | test("Apple Watch"))
    | "simctl watch \(.name) udid=\(.udid) avail=\(.isAvailable) state=\(.state)"' | head -12

  XCODES=()
  while IFS= read -r xc; do
    if [ "$xc" != "$CURRENT" ]; then XCODES+=("$xc"); fi
  done < <(ls -d /Applications/Xcode*.app/Contents/Developer 2>/dev/null | sort -Vr | head -6)

  # 机型名那手只在能解析的 Xcode 上有意义，先给当前 Xcode 试一次
  if [ -n "${WATCH_DEVICE_NAME:-}" ]; then
    run_test "$CURRENT" "platform=watchOS Simulator,name=$WATCH_DEVICE_NAME" && status=0
  fi

  # 每轮 xcodebuild 要解析包，几分钟一趟；最多再试 3 台（Xcode × 设备）
  # bash 3.2（runner 默认 /bin/bash）在 set -u 下展开空数组会报 unbound variable，故先判长度
  tries=0
  if [ "${#XCODES[@]}" -gt 0 ]; then
    for xc in "${XCODES[@]}"; do
      if [ "$status" -eq 0 ] || [ "$tries" -ge 3 ]; then break; fi
      CAND=$(watch_ids "$xc")
      n=$(printf '%s' "$CAND" | grep -c . || true)
      echo "probe $xc watch_concrete_destinations=$n"
      if [ "$n" -eq 0 ]; then continue; fi
      while IFS= read -r udid; do
        if [ -z "$udid" ]; then continue; fi
        tries=$((tries + 1))
        run_test "$xc" "platform=watchOS Simulator,id=$udid" && { status=0; break; }
        if [ "$tries" -ge 3 ]; then break; fi
      done <<< "$CAND"
    done
  fi
fi

exit $status
