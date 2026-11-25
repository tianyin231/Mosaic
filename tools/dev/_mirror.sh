# 由 check.sh 和 pub.sh 引入，不要直接运行。
# 把项目同步到 Linux 本地的镜像目录（不同步 Windows 专用的生成文件，也不同步安卓签名文件和密码），然后获取依赖。

MIRROR="${MOSAIC_MIRROR_DIR:-$HOME/.cache/mosaic-mirror}"
export PATH="$HOME/development/flutter/bin:$PATH"

sync_mirror() {
  mkdir -p "$MIRROR"
  # 被排除的路径不会同步，也不会被 --delete 删掉：镜像目录保留它自己的 .dart_tool/ 和 build/
  rsync -a --delete \
    --exclude '.git/' \
    --exclude '.dart_tool/' \
    --exclude 'build/' \
    --exclude '.flutter-plugins-dependencies' \
    --exclude 'android/local.properties' \
    --exclude 'android/key.properties' \
    --exclude '*.jks' \
    --exclude '*.keystore' \
    --exclude 'android/.gradle/' \
    --exclude '**/flutter/ephemeral/' \
    --exclude 'ios/Flutter/Generated.xcconfig' \
    --exclude 'ios/Flutter/flutter_export_environment.sh' \
    --exclude 'macos/Flutter/ephemeral/' \
    "$SRC/" "$MIRROR/"
  (cd "$MIRROR" && { flutter pub get --offline >/dev/null 2>&1 || flutter pub get >/dev/null; })
}
