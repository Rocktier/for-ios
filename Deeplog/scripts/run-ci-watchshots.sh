#!/usr/bin/env bash
#
# Watch 截图走查的跑法：先直接用手建手表的 id，报「找不到设备」就等一会儿再试，
# 并把 xcodebuild 自己在报错里列出的全限定目的地拿来复跑。
#
# 两条实测依据（都来自本仓 CI）：
# - run `53103841020`：step 7 建表后隔了 3 分多钟（中间有个诊断步骤）才跑测试，
#   `-destination platform=watchOS Simulator,id=<新建手表>` 一次解析成功、测试跑完、四帧落盘。
# - run `53107241371`：建完立刻跑，同一个写法报 `no available devices matched`，
#   而**同一段报错里**又明明列着 `{ platform:watchOS Simulator, arch:arm64, id=<同一台>, OS:26.5, name:ci-watch }`。
#   即目的地解析有竞态；`-showdestinations` 的输出也不能当闸门（它当时只给两条 placeholder）。
#
# 用法：run-ci-watchshots.sh（读 GITHUB_ENV 里的 WATCH_UDID / WATCH_DEVICE_NAME）
set -uo pipefail
cd "$(dirname "$0")/.."

PROJECT=Deeplog.xcodeproj
SCHEME=DeeplogWatch
IOS_SCHEME=DeeplogApp
LOG=/tmp/xcodebuild-watchshots.log
ATT=/tmp/xcodebuild-watchshots-attempt.log
: > "$LOG"
: > "$ATT"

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
       2>&1 | tee "$ATT" | tee -a "$LOG" | tail -60; then
    return 0
  fi
  return 1
}

dest_only_failure() {  # 只认「目的地没解析出来」：测试真跑完的失败不该换写法重跑
  grep -q "Unable to find a device matching" "$ATT"
}

qualified_dest() {  # 从报错自带的清单里抠出含 arch/OS 的全限定目的地
  if [ -z "${WATCH_UDID:-}" ]; then
    return 0
  fi
  grep -oE "platform:watchOS Simulator, arch:[A-Za-z0-9_]+, id:${WATCH_UDID}, OS:[0-9.]+" "$ATT" \
    | { grep "arch:arm64" || true; } | tail -1 \
    | sed -E 's/^platform:watchOS Simulator, /platform=watchOS Simulator,/; s/:/=/g; s/, /,/g'
}

DEVDIR=$(xcode-select -p)
status=1
if [ -n "${WATCH_UDID:-}" ]; then
  # 解析竞态：建完表先让 CoreSimulator 与 Xcode 对齐，比后面几轮 60 秒干等便宜
  echo "等待 90 秒让 Xcode 认到新建设备（run 53107241371 就是建完立刻跑才没解析出来）"
  sleep 90
  DEST="platform=watchOS Simulator,id=$WATCH_UDID"
  for round in 1 2 3; do
    echo "== 第 $round 轮 destination=$DEST"
    if run_test "$DEVDIR" "$DEST"; then
      status=0
      break
    fi
    if ! dest_only_failure; then
      echo "目的地已解析，失败在测试本身，不再换写法重跑"
      break
    fi
    Q=$(qualified_dest || true)
    if [ -n "$Q" ]; then
      echo "报错清单里有全限定目的地：$Q"
      DEST="$Q"
    fi
    echo "仍是目的地问题，等 60 秒后复跑"
    sleep 60
  done
fi

if [ "$status" -ne 0 ]; then
  echo "== 首选路线没跑成，开始诊断 + 兜底 =="
  echo "-- 控制实验：同一 Xcode 对 iOS scheme 能列出几台具体模拟器 --"
  iOS_COUNT=$(DEVELOPER_DIR="$DEVDIR" xcodebuild -showdestinations -project "$PROJECT" -scheme "$IOS_SCHEME" 2>&1 \
    | grep -E "platform:iOS Simulator, id=" | grep -cv placeholder || true)
  echo "ios_concrete_destinations=$iOS_COUNT"
  echo "-- devicectl 眼里的配对设备 --"
  xcrun devicectl list devices 2>&1 | grep -iE "watch|hostname" | head -8 || echo "(devicectl 无输出)"
  echo "-- 最后一次报错列出的手表目的地 --"
  grep -oE "platform:watchOS Simulator, arch:[A-Za-z0-9_]+, id:[0-9A-F-]{36}, OS:[0-9.]+, name:[^}]+" "$ATT" \
    | sort -u | head -12 || echo "(报错里一台都没列)"

  # 镜像自带的同款机型（Series 10 46mm 也是 416x496）也在清单里，能绕开建表竞态
  if [ -n "${WATCH_DEVICE_NAME:-}" ]; then
    run_test "$DEVDIR" "platform=watchOS Simulator,name=$WATCH_DEVICE_NAME" && status=0
  fi
fi

exit $status
