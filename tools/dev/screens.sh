#!/usr/bin/env bash
# AI 环境（Linux）专用：把 App 的各个页面截成图（AI 看不到真机，用它看界面）。
#
# 在镜像目录里跑 tools/dev/screens/screens_test.dart：整个 App + 示例数据，电脑 / 手机 × 浅色 / 深色，另外截两套窄的电脑窗口（820 宽的图标侧栏、360 宽的最窄窗口，只有浅色）。
# 用法：bash tools/dev/screens.sh            # 全部截一遍
#       bash tools/dev/screens.sh vault      # 只截名字里有 vault 的
# 截图在 ~/.cache/mosaic-screens/（每次先清空）
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tools/dev/_mirror.sh
source "$SRC/tools/dev/_mirror.sh"

OUT="${SCREENS_OUT:-$HOME/.cache/mosaic-screens}"
FONTS="$HOME/.cache/mosaic-screens-fonts"
mkdir -p "$FONTS"
for w in Regular Bold; do
  if [ ! -f "$FONTS/NotoSansSC-$w.otf" ]; then
    python3 "$SRC/tools/dev/screens/extract_ttc.py" \
      "/usr/share/fonts/opentype/noto/NotoSansCJK-$w.ttc" "Noto Sans CJK SC" \
      "$FONTS/NotoSansSC-$w.otf"
  fi
done

sync_mirror
cd "$MIRROR"
rm -rf "$OUT"
mkdir -p "$OUT"
LOG="$OUT/run.log"
status=0
SCREENS_OUT="$OUT" SCREENS_FONTS="$FONTS" SCREENS_ONLY="${1:-}" \
  flutter test tools/dev/screens/screens_test.dart >"$LOG" 2>&1 || status=$?
ls "$OUT"
# 排版出错（溢出之类）、异常也是要看的东西：截图照样存，这里列出来
if grep -q "EXCEPTION CAUGHT" "$LOG"; then
  echo "⚠ 截图过程中有错误（完整记录：$LOG）："
  grep -A2 "EXCEPTION CAUGHT\|relevant error-causing widget" "$LOG" | grep -v "^--$" | sort | uniq -c | sort -rn | head -20
fi
echo "截图在 $OUT（flutter test 退出码 $status）"
