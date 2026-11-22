#!/usr/bin/env bash
# AI 环境（Linux）专用：在镜像目录里运行代码生成（drift，ADR-0010），再把生成的文件拷回项目。
#
# 用法：bash tools/dev/gen.sh
#   1. build_runner 生成 *.g.dart
#   2. drift_dev make-migrations 保存当前表结构的快照（drift_schemas/），并生成迁移测试的辅助代码（test/drift/）
# 生成的文件要提交。Windows 上不用跑这个。
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=tools/dev/_mirror.sh
source "$SRC/tools/dev/_mirror.sh"

sync_mirror
cd "$MIRROR"
dart run build_runner build
dart run drift_dev make-migrations

# 拷回：所有 *.g.dart、*.steps.dart，以及 drift_schemas/ 和 test/drift/
while IFS= read -r -d '' f; do
  rel="${f#./}"
  mkdir -p "$SRC/$(dirname "$rel")"
  if ! cmp -s "$f" "$SRC/$rel"; then
    cp "$f" "$SRC/$rel"
    echo "已更新 $rel"
  fi
done < <(find ./lib ./test ./drift_schemas \( -name '*.g.dart' -o -name '*.steps.dart' -o -path './drift_schemas/*' -o -path './test/drift/*' \) -type f -print0 2>/dev/null)
