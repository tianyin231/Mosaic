#!/usr/bin/env bash
# AI 环境（Linux）专用：把项目同步到 Linux 本地的镜像目录，再运行格式检查、静态检查和测试。
#
# 为什么不直接在项目文件夹里跑 flutter：
#   项目在 Windows 磁盘上，和 Windows 共用 .dart_tool/。在 Linux 上跑 flutter 会把里面的路径
#   改成 Linux 路径，Windows 那边再运行时就可能出问题；而且这个磁盘不支持符号链接，部分插件会出错。
#   所以 .dart_tool/、build/ 只归 Windows 使用，Linux 端在镜像目录里检查。
#
# 用法：bash tools/dev/check.sh            # 格式检查 + flutter analyze + flutter test
#       bash tools/dev/check.sh test/xxx   # 只跑指定的测试
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tools/dev/_mirror.sh
source "$SRC/tools/dev/_mirror.sh"

sync_mirror
cd "$MIRROR"

echo "==> 格式检查"
if ! dart format --output=none --set-exit-if-changed lib test; then
  echo "✗ 上面这些文件格式不对。请在项目文件夹里运行：dart format lib test" >&2
  exit 1
fi

echo "==> flutter analyze"
flutter analyze

# 插件验证（spike/plugins）：QuickJS 的 Linux 库要能找到，测试里才能跑插件脚本
QJS_DIR="$(ls -d "$HOME"/.pub-cache/hosted/pub.dev/flutter_js-*/linux/shared 2>/dev/null | tail -1 || true)"
if [ -n "$QJS_DIR" ]; then export LD_LIBRARY_PATH="$QJS_DIR${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"; fi

echo "==> flutter test"
flutter test "$@"

echo "✓ 全部通过"
