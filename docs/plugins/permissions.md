# 权限

要用 App 的能力，先在 `plugin.json` 的 `permissions` 里声明。没声明就调用：**调用不成功，错误显示在插件界面下面**，App 不会崩。
导入时把声明的权限列给用户看，确认了才装；更新时标出**新要的**。装好以后在插件详情里随时能看到。

| 权限 | 可以用什么 | 范围 |
|---|---|---|
| `storage` | `mosaic.storage` | 只能读写**这个插件自己**的数据，看不到别的插件、别的模块的 |
| `network` | `mosaic.fetch` | 读取任意 http / https 地址的内容（只有 GET） |
| `timer` | `setTimeout`、`setInterval` | **第 2 版。** Mosaic 开着的时候到时间自动运行 |
| `pickFile` | `mosaic.pickFile`、`mosaic.images` | **第 3 版。** 读用户在选择框里**亲手选的**文件、图片。拿不到路径，不能自己翻文件夹，不能写 |
| `clipboardWrite` | `mosaic.copy` | **第 2 版。** 用户点了之后 5 秒内能写剪贴板。**只能写** |
| `notification` | `mosaic.notify` | **第 4 版。** 弹系统通知；也能排到以后，由系统按时弹出来，**Mosaic 关着也会弹**。通知上一定带插件的名字；排着的最多 8 条，马上弹的每分钟最多 5 条 |

不用声明就能用的：`setState`、`on`、`onCommand`、`toast`、`log`。

代码里是 `PluginPermission`（`lib/core/module/plugin_info.dart`），名字一样；**名字定下来就不改**。
加新权限时：枚举、这张表、`app_zh.arb` 里的说明、接口版本一起改（`test/core/module/plugin_info_test.dart` 会检查这张表）。

## 永远不开放的

- 2FA（验证器）的任何数据和操作，声明什么权限都不行（AGENTS 铁律 2、7）
- 别的插件、别的模块的数据和设置
- **文件的路径、列文件夹、写文件**：只给用户选的那一个文件的名字、大小和文字内容；选择框也只能在用户点了之后弹
- **图片的内容**：插件只拿到 id，能显示，读不到像素，也就没法传出去；存的是缩小重新编码的副本，没有拍摄位置
- **读剪贴板**：用户可能刚复制过密码、验证码。写也只能在用户点了之后，不然插件可以在后台偷偷换掉复制的内容（比如换成别人的收款地址）
- **冒充别的 App 发通知**：通知上一定显示是哪个插件发的；插件只能管自己的通知，碰不到别的插件、音乐的通知
- 绕过权限联网：rfw 自带的 `Image`、`Container`（能自己去网上拿图片）不给插件用；QuickJS 自带的 fetch / XMLHttpRequest 不打开

## 怎么实现的（给改 App 的人看）

JS 只能通过一个通道（`sendMessage('mosaic', JSON)`）和 App 说话，**权限在 Dart 这边、在这一个地方检查**。
JS 里的 `mosaic` 对象只是个壳，改它绕不过权限。新接口一律在同一个地方检查。

原生插件不声明权限：它们跟着 App 一起编译、一起更新，和 App 本身一样可信。
