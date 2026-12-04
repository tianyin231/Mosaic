# ADR-0022 密码模块的加密：cryptography（AES-GCM）+ crypto（HMAC、自己串 PBKDF2）；钥匙放 flutter_secure_storage

- 状态：已采纳（2026-12-04 用户选「cryptography + crypto（推荐）」）
- 日期：2026-12-04

## 背景

P6-2：密码模块（ADR-0021）要用到

- **AES-256-GCM**：`vault.bin` 和备份文件的加密
- **PBKDF2-HMAC-SHA256，60 万次**：加密备份的口令 → 钥匙（和栖钥一样，才能互相导入）
- **HMAC-SHA1 / SHA256 / SHA512**：算 TOTP 验证码
- **安全随机数**：钥匙、盐、IV、密码生成器
- **系统安全存储**：放 `vault.bin` 的钥匙（Windows DPAPI、安卓 Keystore）

候选包在 AI 的 Linux 上实测（`dart compile exe`，和正式版一样是 AOT），60 万次 PBKDF2、加密 1 MB，结果都和 Python `hashlib`、Node（OpenSSL）对得上：

| 方案 | PBKDF2 60 万次 | AES-GCM 1 MB | 其他 |
|---|---|---|---|
| `crypto` 3.0.8（dart.dev 官方，已经是间接依赖）+ 自己串 PBKDF2 | **1.6 秒** | 没有 | 只有哈希和 HMAC |
| `cryptography` 2.9.0（dint.dev，Apache-2.0）纯 Dart | 3.4 秒 | **0.1 秒** | 2023-09 到 2025-11 没发过版本 |
| `pointycastle` 4.0.0（bouncycastle.org，MIT） | 8.5 秒 | 1.2 秒 | 太慢 |
| `webcrypto` 0.6.2（google.dev） | 最快（BoringSSL） | 最快 | 每次编译从源码编 BoringSSL（15 MB 源码），Windows 上要另装 NASM |

`cryptography_flutter`（安卓上换成系统的 `PBKDF2WithHmacSHA256`）不支持 Windows，安卓上快多少也不确定，又多一个原生插件。

系统安全存储只有 `flutter_secure_storage` 合适：11.2.0（2026-09），BSD-3，Windows 用 DPAPI（Dart FFI，要 `win32` ^6.0.1，我们锁的是 6.4.0），数据文件在应用数据目录的 `flutter_secure_storage.dat`；安卓要 minSdk 24、compileSdk 37（和我们一样），README 建议关掉安卓的自动备份（和模块说明 5.2 节一致）。

## 决定

1. **AES-256-GCM 用 `cryptography` 的 `DartAesGcm`**（`encryptSync` / `decryptSync`）：纯 Dart、不分平台，能在后台 isolate 里同步调用。输出拼成「密文 + 16 字节标签」，和浏览器 WebCrypto（栖钥）一样
2. **HMAC 用 `crypto`**（升成直接依赖），**PBKDF2 自己用 HMAC 串**（`core/services/secure/pbkdf2.dart`，RFC 8018，三十几行）：比 `cryptography` 自带的快一倍
3. 安全随机数用 Dart 自带的 `Random.secure()`，不用包
4. **系统安全存储用 `flutter_secure_storage` ^11.2.0**，P6-3 真正用到时再加（这一步不加，免得现在就多编一个原生插件）。只经过 `core/services/secure/key_store.dart`（`KeyStore` 接口，测试用内存版）。安卓上不关整个 App 的备份（`allowBackup="false"` 会连曲库、歌单、设置都不备份了），只排除 `modules/authenticator/` 和它的设置文件：`FlutterSecureStorage.xml`、`FlutterSecureKeyStorage.xml`、`FlutterSecureStorageConfiguration.xml`、`FlutterSecureStorageConfiguration:FlutterSecureStorage.xml`（用默认选项时的名字，照 11.2.0 的源码找的；以后升级要再对一遍）
5. 不加 `cryptography_flutter`、`pointycastle`、`webcrypto`
6. 加密的代码都在 `core/services/secure/`（`aes_gcm.dart`、`pbkdf2.dart`、`password_seal.dart`、`secure_random.dart`），模块里不直接用加密包；PBKDF2 一律经过 `password_seal.dart` 放进 `Isolate.run`

## 理由

- PBKDF2 只在导入、导出加密备份时跑（平时打开「密码」用系统里存的钥匙），但手机上还是希望 3 秒以内（模块说明第 8 节），`cryptography` 自带的在 AI 环境就要 3.4 秒
- PBKDF2 的结构很简单（HMAC 反复算再异或），自己串不是「自己发明加密」；HMAC 本身用官方的。正确性用三层核对：RFC 7914 的官方向量、Python `hashlib`、栖钥用浏览器 WebCrypto 生成的真实备份
- AES-GCM 必须用现成的实现，`cryptography` 比 `pointycastle` 快 10 倍以上
- 只新加一个包（`cryptography`），它依赖的 `ffi`、`meta`、`crypto`、`collection`、`typed_data` 锁文件里都已经有了；它没有原生代码，Windows、安卓编译不受影响

## 代价与风险

- `cryptography` 停更过两年。我们只用它最基础的 AES-GCM（接口稳定），真不维护了可以换成别的实现，影响只在 `aes_gcm.dart` 一个文件
- PBKDF2 是我们自己的代码：要一直有测试守着（RFC 向量、和栖钥互相解开）。2026-12-04 临时改坏过（异或改成赋值），测试会红
- 纯 Dart 的加密不防「同一台机器上读内存、测耗时」的攻击；按模块说明第 10 节，这些本来就不防
- 60 万次 PBKDF2 在手机上要多久还没实测（P6-6 导入导出时在手机上看）

## 考虑过的其他方案

- **只用 `cryptography`**（PBKDF2 也用它的）：少写三十几行，但慢一倍
- **`webcrypto`**：最快、和栖钥用的是同一套接口，但每次编译要从源码编 BoringSSL，Windows 要装 NASM，又是一次装 ATL 那样的折腾（P4-4c-1）
- **`pointycastle`**：纯 Dart、老牌，但 PBKDF2 8.5 秒、AES-GCM 1.2 秒/MB，太慢
- **`cryptography_flutter`**：只有安卓、苹果用系统实现，Windows 还是纯 Dart；多一个原生插件
- **自己写 DPAPI / Keystore 的原生代码代替 `flutter_secure_storage`**：几百行原生代码要自己维护，没必要
