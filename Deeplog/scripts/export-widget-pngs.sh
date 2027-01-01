#!/usr/bin/env bash
# 从 xcresult 里把组件渲染图导出来。
#
# WidgetLayoutRenderTests 把三种尺寸渲成 PNG 后挂成 XCTAttachment
# （lifetime = .keepAlways），图片就躺在 xcresult 里。这一步把它导出来，
# 好让人真的看一眼三个尺寸长什么样，而不是只知道「字节数 > 3000」。
#
# 用法：scripts/export-widget-pngs.sh [TestResults.xcresult] [输出目录]
#
# 导出失败不当失败处理：图的用途是给人看，测试是否通过由 xcodebuild 的
# 退出码负责。真导不出来时打 warning，不把整个 job 弄红。

set -uo pipefail

BUNDLE="${1:-TestResults.xcresult}"
OUT="${2:-widget-pngs}"

if [ ! -d "$BUNDLE" ]; then
  echo "::warning::没有找到 ${BUNDLE}，跳过组件渲染图导出"
  exit 0
fi

rm -rf "$OUT"
mkdir -p "$OUT"

if ! xcrun xcresulttool export attachments --path "$BUNDLE" --output-path "$OUT"; then
  echo "::warning::xcresulttool 导出附件失败，这次没有渲染图可看"
  exit 0
fi

# 导出出来的文件名是编号，manifest.json 里才有挂附件时起的名字
# （widget-small / widget-medium / widget-large / widget-medium-empty，
#  以及 1.4 的 StandBy 与锁屏卡片：widget-standby / widget-standby-accented /
#  widget-lockscreen / widget-glance-standby）。
# 注意 xcresulttool 会在语义名后面再拼 `_0_<UUID>`，这里一并剥掉。
python3 - "$OUT" <<'PY'
import json
import os
import re
import shutil
import sys

out = sys.argv[1]
manifest = os.path.join(out, "manifest.json")
if not os.path.exists(manifest):
    print("::warning::没有 manifest.json，附件名无法还原")
    sys.exit(0)

with open(manifest, encoding="utf-8") as fh:
    entries = json.load(fh)

# widget-small_0_DDA7ED7A-23F5-4301-B70D-C96EF5786B46.png -> widget-small.png
UUID_SUFFIX = re.compile(r"_\d+_[0-9A-Fa-f-]{36}$")

moved = []
for entry in entries:
    for attachment in entry.get("attachments", []):
        exported = attachment.get("exportedFileName")
        if not exported:
            continue
        src = os.path.join(out, exported)
        if not os.path.exists(src):
            continue

        name = attachment.get("suggestedHumanReadableName") or exported
        stem, ext = os.path.splitext(name)
        stem = UUID_SUFFIX.sub("", stem)
        if not ext:
            ext = ".png"
        dst = os.path.join(out, stem + ext)

        if os.path.abspath(src) == os.path.abspath(dst):
            moved.append(dst)
            continue
        shutil.move(src, dst)
        moved.append(dst)

print("导出 %d 张：" % len(moved))
for path in sorted(moved):
    print("  %-28s %7d bytes" % (os.path.basename(path), os.path.getsize(path)))
PY

# 尺寸与真不真空，直接从日志能读出来，省得每次都开图片看
echo "--- 像素尺寸 ---"
for image in "$OUT"/*.png; do
  [ -f "$image" ] || continue
  dims=$(sips -g pixelWidth -g pixelHeight "$image" 2>/dev/null | tail -2 | awk '{printf "%s ", $2}')
  echo "  $(basename "$image") -> ${dims}"
done
