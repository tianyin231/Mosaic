#!/usr/bin/env bash
# AI 环境（Linux）专用：在镜像目录里运行 flutter pub 命令，再把 pubspec.yaml 和 pubspec.lock 拷回项目。
# 原因见 tools/dev/check.sh 开头的说明。
#
# 用法：bash tools/dev/pub.sh add go_router
#       bash tools/dev/pub.sh remove cupertino_icons
#       bash tools/dev/pub.sh outdated
# 改完依赖后，Windows 上运行 flutter run 前要先跑一次 flutter pub get。
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tools/dev/_mirror.sh
source "$SRC/tools/dev/_mirror.sh"

sync_mirror
cd "$MIRROR"
flutter pub "$@"

for f in pubspec.yaml pubspec.lock; do
  if ! cmp -s "$MIRROR/$f" "$SRC/$f"; then
    cp "$MIRROR/$f" "$SRC/$f"
    echo "已更新项目里的 $f"
  fi
done
