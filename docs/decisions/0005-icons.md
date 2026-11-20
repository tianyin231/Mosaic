# ADR-0005 图标：自带 Phosphor 图标字体，不用 phosphor_flutter 包

- 状态：已采纳
- 日期：2026-11-20

## 背景
ADR-0004 选了 Phosphor 图标，原计划通过 `phosphor_flutter` 包引入。P1-3 准备加这个包时检查发现：
1. 它最新的版本 2.1.0 发布于 2024-05，到现在一年半没有更新（不满足 CONVENTIONS 第 8 节「近 12 个月有更新」）
2. **和 Flutter 3.50 不兼容**：它的 `PhosphorIconData extends IconData`，而 Flutter 3.50 里 `IconData` 已经是 `final class`，不能再被继承，编译会直接报错

## 决定
图标还是用 Phosphor，但不通过第三方包，改成自己带字体文件：
- 字体：`assets/fonts/phosphor/Phosphor.ttf`（普通版）、`Phosphor-Fill.ttf`（实心版），来自官方 npm 包 `@phosphor-icons/web` 2.1.2，MIT 许可
- 常量：`lib/design/icons/app_icons.dart`，由 `tools/dev/icons/gen_icons.py` 按 `tools/dev/icons/icons.txt` 生成。用到新图标时，在 icons.txt 里加一行再运行脚本
- 许可证登记到「关于」页的开源许可里

## 理由
- 图标和原型、DESIGN.md 完全一样，设计不受影响
- 少一个依赖，也不用等第三方包适配新版 Flutter
- 只生成用到的图标常量，代码清楚；发布版编译时 Flutter 会自动裁掉没用到的图标，字体体积不是问题

## 代价与风险
- Phosphor 出新图标时要手动更新字体和码位表（`phosphor_codepoints.json`），一般很少需要
- 调试版会带完整的两个字体（约 0.9 MB），发布版只保留用到的图标

## 考虑过的其他方案
- **phosphor_flutter**：编译不过，见上面
- **把 phosphor_flutter 的源码复制进来改**：要维护几千个常量，没必要
- **换成别的图标库**：设计已经按 Phosphor 定稿，没理由换
