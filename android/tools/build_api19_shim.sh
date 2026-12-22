#!/bin/sh
# 构建 API19 兼容垫片库 libapi19shim.so（ARM 32 位，随 PiliPala APK 的 lib/armeabi-v7a 一起打包）
#
# 用法：在 apps/PiliPala/android 目录下执行
#   sh tools/build_api19_shim.sh
#
# 注意：NDK r27 最低只支持 API21 的 sysroot，这里用 API21 目标编译，但源码只调用
# API19 设备 libc 里真实存在的符号；构建脚本最后会做一次未定义符号对照检查。
set -e

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
ANDROID_DIR=$(cd "$SCRIPT_DIR/.." && pwd)
SRC="$ANDROID_DIR/app/src/main/cpp/api19_shim/api19_shim.c"
OUT_DIR="$ANDROID_DIR/app/src/main/jniLibs/armeabi-v7a"
OUT="$OUT_DIR/libapi19shim.so"

NDK=${ANDROID_NDK_HOME:-/Volumes/data/AndroidSDK/ndk/27.0.12077973}
TOOLCHAIN="$NDK/toolchains/llvm/prebuilt/darwin-x86_64/bin"
CC="$TOOLCHAIN/armv7a-linux-androideabi21-clang"
READELF="$TOOLCHAIN/llvm-readelf"

mkdir -p "$OUT_DIR"

# -fPIC：共享库必需；--hash-style=both：兼容 API19 老 bionic 链接器的符号哈希表
CCFLAGS="-target armv7a-linux-androideabi21 -fPIC -O2 -fvisibility=default -Wall -Wextra"

# shellcheck disable=SC2086
"$CC" $CCFLAGS -shared -Wl,--hash-style=both -Wl,-soname,libapi19shim.so \
    -o "$OUT" "$SRC"

echo "built: $OUT"
"$READELF" -d "$OUT" | grep -E 'SONAME|NEEDED'
echo "--- undefined symbols ---"
"$READELF" --dyn-syms --wide "$OUT" | awk '$7 == "UND" { print $8 }' | sort -u
