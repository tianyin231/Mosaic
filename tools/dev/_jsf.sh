# 由 check.sh 引入，不要直接运行。
# 脚本插件的 JS 引擎（jsf，ADR-0015）在测试里要用 Linux 的库：从包里带的 C 源码编一次，按版本缓存。
# 只给 AI 端跑测试用；App 里的库由各平台自己的构建带上（Windows 用包里的 jsf.dll，安卓现场编译）。

ensure_jsf() {
  local version src out
  version="$(awk '/^  jsf:$/{f=1} f&&/version:/{gsub(/"/,"",$2); print $2; exit}' "$SRC/pubspec.lock")"
  [ -n "$version" ] || return 0
  src="$HOME/.pub-cache/hosted/pub.dev/jsf-$version/src"
  out="$HOME/.cache/mosaic-jsf/$version/libjsf.so"
  if [ ! -f "$out" ] && [ -d "$src" ]; then
    echo "==> 编译测试用的 JS 引擎（jsf ${version}，只编一次）"
    mkdir -p "$(dirname "$out")"
    "${CC:-cc}" -shared -fPIC -O2 -std=gnu11 -fwrapv -w -D_GNU_SOURCE \
      -DCONFIG_VERSION="\"$(tr -d ' \r\n' < "$src/quickjs/VERSION")\"" \
      -I"$src" -I"$src/quickjs" "$src/jsf.c" \
      "$src"/quickjs/{quickjs,libregexp,libunicode,cutils,dtoa}.c \
      -o "$out.tmp" -lm -lpthread -ldl
    mv "$out.tmp" "$out"
  fi
  export JSF_LIBRARY_PATH="$out"
}
