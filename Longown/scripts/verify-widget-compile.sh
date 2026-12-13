#!/usr/bin/env bash
#
# 编译校验 widget 扩展 + 断言产物真的被打进 App。
#
# 背景：1.1 为了先上 IAP，把 LongownWidget target 整块注释掉了（那时候
# com.rocktier.longown.widget 没在开发者后台注册，archive 拿不到 profile）。
# 副作用是 Sources/LongownWidget 那批源码在 CI 里从未被编译过，而 1.2 的
# 灵动岛与三尺寸桌面组件全在那批文件里。
#
# 2026-12-01 App ID 与 App Group 都已注册/分配，target 已在 project.yml 里
# 正式放开。本脚本现在校验的就是**真实配置**（不再改写 spec）：
# 编 App scheme（顺带编扩展），最后断言 LongownApp.app/PlugIns/LongownWidget.appex 存在。
# 模拟器 + CODE_SIGNING_ALLOWED=NO 不需要任何 provisioning profile。
#
# 用法：scripts/verify-widget-compile.sh
set -euo pipefail
cd "$(dirname "$0")/.."

PROJ="Longown.xcodeproj"
DERIVED=".widget-build"

echo "==> 生成工程（project.yml 已含 widget target）"
xcodegen generate --spec project.yml >/dev/null

if ! grep -q "LongownWidget" project.yml; then
  echo "ERROR: project.yml 里没有 LongownWidget target —— 又被注释掉了？"
  exit 1
fi

echo "==> 编译 App scheme（含 widget 扩展，模拟器，不签名）"
rm -rf "$DERIVED"
set -o pipefail
xcodebuild build \
  -project "$PROJ" \
  -scheme LongownApp \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$DERIVED/dd" \
  CODE_SIGNING_ALLOWED=NO \
  | tail -150

APPEX="$DERIVED/dd/Build/Products/Debug-iphonesimulator/LongownApp.app/PlugIns/LongownWidget.appex"
echo "==> 断言产物：$APPEX"
if [ ! -d "$APPEX" ]; then
  echo "ERROR: 没找到 LongownWidget.appex —— 扩展没被嵌入 App。"
  echo "（这个断言就是为了让「假绿」不再发生：编过不等于打进去了）"
  exit 1
fi

echo "==> 扩展信息"
/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APPEX/Info.plist"
/usr/libexec/PlistBuddy -c 'Print :NSExtension:NSExtensionPointIdentifier' "$APPEX/Info.plist"
echo "==> widget 编译与嵌入校验通过"
