#!/usr/bin/env python3
"""把脚本插件的文档合成一个文件 docs/plugins/all-in-one.md（P4-5a）。

给不能读项目文件的 AI（网页上的聊天）一次发过去：给 AI 的说明 + 全部接口文档 + 模板。
改了 docs/plugins/ 下的文档或模板以后运行（在项目文件夹里）：

    python3 tools/dev/plugin_docs/gen_all_in_one.py

test/app/plugins/plugin_docs_test.dart 用同样的规则检查它是不是最新的，规则改了两边一起改。
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3] / "docs" / "plugins"
DOCS = ["for-ai.md", "README.md", "manifest.md", "ui.md", "api.md", "permissions.md"]
TEMPLATE = [("plugin.json", "json"), ("ui.rfwtxt", ""), ("main.js", "js")]
HEADER = (
    "<!-- 合成的文件，不要手改。改了 docs/plugins/ 下的文档或模板以后运行："
    "python3 tools/dev/plugin_docs/gen_all_in_one.py -->"
)


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8").rstrip("\n")


def build() -> str:
    template = ["# 模板：template/"]
    for name, lang in TEMPLATE:
        template.append(f"## {name}\n\n```{lang}\n{read(ROOT / 'template' / name)}\n```")
    parts = [HEADER, *(read(ROOT / d) for d in DOCS), "\n\n".join(template)]
    return "\n\n---\n\n".join(parts) + "\n"


if __name__ == "__main__":
    out = ROOT / "all-in-one.md"
    out.write_text(build(), encoding="utf-8", newline="\n")
    print(f"写好了 {out}")
