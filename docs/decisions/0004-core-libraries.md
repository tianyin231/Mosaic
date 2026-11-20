# ADR-0004 核心库选型

- 状态：已采纳
- 日期：2026-11-19

## 背景
需要定下状态管理、路由、存储这些「地基」库。选择标准：成熟、四个平台都支持、AI 熟悉、样板代码少、代码生成尽量少。

## 决定

| 用途 | 选择 | 引入阶段 |
|---|---|---|
| 状态管理 | flutter_riverpod（手写 Notifier，**不用**代码生成） | P0 |
| 路由 | go_router（用 StatefulShellRoute 保住各模块的页面状态） | P0 |
| 简单设置 | shared_preferences | P0 |
| 应用目录 | path_provider | P0 |
| 日志 | logging（Dart 官方的包） | P0 |
| ID | uuid（v7） | P0 |
| 图标 | phosphor_flutter | P1 |
| 桌面窗口 | window_manager | P1 |
| 数据库 | drift（SQLite；这是全项目**唯一**用代码生成的库） | P2 |

具体版本在 P0-6 引入时锁定，以 `pubspec.lock` 为准。

## 理由
- **Riverpod**：编译期安全、容易测试、适合模块化；不用代码生成，可以少一个 build_runner 步骤，新手和 AI 都更不容易出错
- **go_router**：Flutter 官方团队维护；嵌套路由和外壳路由很适合「外壳 + 模块」的结构
- **drift**：类型安全的 SQLite，四个平台都支持，迁移机制完善，有迁移测试工具；万首级别的曲库查询也没问题
- **phosphor_flutter**：有多种字重（Thin/Light/Regular/Bold/Fill），容易做出有层次的精致感

## 代价与风险
- 不用代码生成，Riverpod 的写法会稍微啰嗦一点
- drift 需要 build_runner；改了表结构要记得重新生成代码

## 考虑过的其他方案
- **Bloc**：样板代码多
- **GetX**：「魔法」太多，耦合重，不利于长期维护
- **Provider**：比较老，功能不如 Riverpod
- **Isar / Hive**：维护状态不稳定；对曲库这类关系型查询，SQLite 更合适
- **freezed / json_serializable**：会增加代码生成步骤；我们手写模型类就够了

## 后续
- 2026-11-20：phosphor_flutter 和 Flutter 3.50 不兼容，图标改为自带 Phosphor 字体，见 ADR-0005
