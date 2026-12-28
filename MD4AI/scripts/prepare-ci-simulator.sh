#!/usr/bin/env bash
#
# 为 CI 准备可用且能被 xcodebuild 发现的 iOS 模拟器，并将 UDID 写入 GITHUB_ENV。
#
# 背景：macos-26-arm64 (Xcode 26.6) 上刚创建的模拟器在首启 Data Migration
# 期间偶发拖住 CoreSimulatorService，导致 xcodebuild 查找 destination 120s
# 超时并退化为仅剩 placeholder（exit code 70）。本脚本提供：
# 1. latest 版本优先复用 runner 预装模拟器，跳过耗时的冷开机迁移；
# 2. 支持 no-boot（用于先 build-for-testing 再开机测试，避免迁移期卡编译）；
# 3. 通过 xcodebuild -showdestinations 实测设备可见性，不可见时自愈重启。
#
# 用法：scripts/prepare-ci-simulator.sh <version|latest> <sim-name> <preferred-device> [boot|no-boot]
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-latest}"
SIM_NAME="${2:-ci-iphone}"
PREFERRED_DEVICE="${3:-iPhone 17 Pro Max}"
BOOT_MODE="${4:-boot}"

# Device family guard: the reuse/creation fallbacks below used to hardcode "iPhone",
# which silently handed an iPhone UDID to an iPad request (wrong pixel size, green CI).
FAMILY="${PREFERRED_DEVICE%% *}"

# 首次运行初始化 Xcode / CoreDevice 组件，避免冷 VM 首次调用卡死
xcodebuild -runFirstLaunch >/dev/null 2>&1 || true

if [ "$VERSION" = "latest" ]; then
  RUNTIME_ID=$(xcrun simctl list runtimes -j | jq -r '.runtimes | map(select(.identifier | test("SimRuntime[.]iOS-")) | select(.isAvailable != false)) | sort_by(.version) | last | .identifier')
else
  RUNTIME_ID=$(xcrun simctl list runtimes -j | jq -r --arg v "$VERSION" '.runtimes[] | select(.version==$v and (.isAvailable != false)) | .identifier' | head -1)
fi

if [ -z "$RUNTIME_ID" ] || [ "$RUNTIME_ID" = "null" ]; then
  echo "ERROR: iOS runtime ($VERSION) not found" >&2
  xcrun simctl list runtimes >&2
  exit 1
fi

# 优先复用已有 UDID（同一 job 前一步 no-boot 阶段创建的），其次复用同 runtime 下预装设备
EXISTING_UDID="${UDID:-}"
UDID="$EXISTING_UDID"
if [ -z "$UDID" ] && [ "$VERSION" = "latest" ]; then
  UDID=$(xcrun simctl list devices available -j | jq -r --arg rt "$RUNTIME_ID" --arg dev "$PREFERRED_DEVICE" --arg fam "$FAMILY" '
    (.devices[$rt] // [])
    | (map(select(.name == $dev))
       + (map(select(.name | startswith($fam))) | (map(select(.name | test("Pro"))) + map(select(.name | test("Pro") | not)))))
    | .[0].udid // empty
  ')
fi

if [ -z "$UDID" ]; then
  DEVICE_TYPE=$(xcrun simctl list devicetypes | grep -m1 "$PREFERRED_DEVICE (" | sed 's/.*(//; s/)//' || true)
  if [ -z "$DEVICE_TYPE" ]; then
    DEVICE_TYPE=$(xcrun simctl list devicetypes -j | jq -r --arg fam "$FAMILY" '[.devicetypes[] | select(.name | startswith($fam))] | last | .identifier')
    if [ -z "$DEVICE_TYPE" ] || [ "$DEVICE_TYPE" = "null" ]; then
      echo "ERROR: no $FAMILY devicetype available (requested: $PREFERRED_DEVICE)" >&2
      xcrun simctl list devicetypes >&2
      exit 1
    fi
  fi
  echo "Creating simulator name=$SIM_NAME device=$DEVICE_TYPE runtime=$RUNTIME_ID"
  UDID=$(xcrun simctl create "$SIM_NAME" "$DEVICE_TYPE" "$RUNTIME_ID")
else
  echo "Reusing simulator UDID=$UDID runtime=$RUNTIME_ID"
fi

SIM_DEVICE_NAME=$(xcrun simctl list devices -j | jq -r --arg u "$UDID" '[.devices[][] | select(.udid==$u)][0].name // "unknown"')
echo "Selected UDID=$UDID name=$SIM_DEVICE_NAME family=$FAMILY (boot_mode=$BOOT_MODE)"
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "SIM_DEVICE_NAME=$SIM_DEVICE_NAME" >> "$GITHUB_ENV"
fi
if [ -z "$EXISTING_UDID" ] && [ -n "${GITHUB_ENV:-}" ]; then
  echo "UDID=$UDID" >> "$GITHUB_ENV"
fi

wait_boot_if_needed() {
  if [ "$BOOT_MODE" = "boot" ]; then
    xcrun simctl bootstatus "$UDID" -b || true
  fi
}

check_xcodebuild_sees_udid() {
  local out
  out=$(xcodebuild -showdestinations -project MD4AI.xcodeproj -scheme All2MDApp 2>&1 || true)
  echo "$out" | head -n 40
  echo "$out" | grep -q "$UDID"
}

wait_boot_if_needed

# boot 模式的判据只认「真的起来了」。
# 为什么不复用 -showdestinations 闸门：设备在 Data Migration 期间会被
# xcodebuild -showdestinations 漏列（2026-12-07 storekit-live 实测：同一 UDID
# 上一步 build-for-testing 被接受、这一步 gate 判死），闸门会把正常设备误杀。
if [ "$BOOT_MODE" = "boot" ]; then
  for attempt in 1 2 3; do
    if xcrun simctl list devices | grep -q "$UDID.*(Booted)"; then
      echo "Simulator $UDID is booted (attempt $attempt)"
      exit 0
    fi
    echo "Attempt $attempt: $UDID not Booted yet; re-booting..."
    xcrun simctl boot "$UDID" >/dev/null 2>&1 || true
    sleep 10
  done
  echo "ERROR: Simulator $UDID never reached Booted state" >&2
  xcrun simctl list devices >&2
  exit 1
fi

for attempt in 1 2; do
  if check_xcodebuild_sees_udid; then
    echo "Simulator $UDID is visible to xcodebuild (attempt $attempt)"
    exit 0
  fi
  echo "Attempt $attempt: $UDID missing in xcodebuild destinations; resetting CoreSimulatorService..."
  xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true
  killall Simulator >/dev/null 2>&1 || true
  killall -9 com.apple.CoreSimulator.CoreSimulatorService >/dev/null 2>&1 || true
  sleep 5
  xcrun simctl list devices >/dev/null 2>&1 || true
  wait_boot_if_needed
done

echo "ERROR: Simulator $UDID still not visible in xcodebuild destinations" >&2
xcrun simctl list devices >&2
exit 1
