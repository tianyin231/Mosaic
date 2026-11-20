#!/usr/bin/env python3
"""根据 icons.txt 生成 lib/design/icons/app_icons.dart。

图标字体是 Phosphor（MIT 许可），文件在 assets/fonts/phosphor/。
码位表 phosphor_codepoints.json 来自 @phosphor-icons/web 2.1.2 的 style.css。

用法（在项目根目录）：python3 tools/dev/icons/gen_icons.py
"""
import json
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[3]
HERE = pathlib.Path(__file__).resolve().parent
OUT = ROOT / "lib" / "design" / "icons" / "app_icons.dart"

# Dart 的保留字不能当名字用，遇到了就在后面加 Icon
DART_RESERVED = {
    "assert", "break", "case", "catch", "class", "const", "continue", "default",
    "do", "else", "enum", "extends", "false", "final", "finally", "for", "if",
    "in", "is", "new", "null", "rethrow", "return", "super", "switch", "this",
    "throw", "true", "try", "var", "void", "while", "with",
}


def camel(name: str) -> str:
    head, *rest = name.split("-")
    result = head + "".join(part[:1].upper() + part[1:] for part in rest)
    return result + "Icon" if result in DART_RESERVED else result


def main() -> int:
    codepoints = json.loads((HERE / "phosphor_codepoints.json").read_text("utf-8"))["codepoints"]
    names = []
    for line in (HERE / "icons.txt").read_text("utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line not in codepoints:
            print(f"✗ Phosphor 里没有叫 {line} 的图标", file=sys.stderr)
            return 1
        if line in names:
            print(f"✗ {line} 重复了", file=sys.stderr)
            return 1
        names.append(line)

    lines = [
        "// 由 tools/dev/icons/gen_icons.py 根据 tools/dev/icons/icons.txt 生成，不要手改。",
        "// 要加图标：在 icons.txt 里加一行，再运行 python3 tools/dev/icons/gen_icons.py",
        "",
        "import 'package:flutter/widgets.dart';",
        "",
        "/// App 用的图标：Phosphor（MIT 许可），平时用普通版，选中时用实心版（名字带 Fill）。",
        "///",
        "/// 没用 phosphor_flutter 包，原因见 docs/decisions/0005-icons.md。",
        "/// 发布版编译时只会保留用到的图标，不用担心字体体积。",
        "abstract final class AppIcons {",
    ]
    for name in sorted(names):
        cp = codepoints[name]
        ident = camel(name)
        lines.append(f"  /// {name}")
        lines.append(f"  static const IconData {ident} = IconData(0x{cp:x}, fontFamily: _regular);")
        lines.append(f"  static const IconData {ident}Fill = IconData(0x{cp:x}, fontFamily: _fill);")
    lines += [
        "",
        "  static const String _regular = 'Phosphor';",
        "  static const String _fill = 'PhosphorFill';",
        "}",
        "",
    ]
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("\n".join(lines), "utf-8")
    print(f"✓ 生成了 {len(names)} 个图标 → {OUT.relative_to(ROOT)}")
    if shutil.which("dart"):
        subprocess.run(["dart", "format", str(OUT)], check=True)
    else:
        print("（没找到 dart 命令，记得再运行一次 dart format lib）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
