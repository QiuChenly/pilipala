#!/bin/sh
# 为 media_kit 预编译的 ARM 32 位原生库补上对 libapi19shim.so 的 DT_NEEDED 依赖
#
# 用法（在 apps/PiliPala/android 目录下执行；需先跑过 sh tools/build_api19_shim.sh）：
#   sh tools/patch_native_libs_api19.sh <输入目录>
#
# 背景：
#   Android 4.4.4（API19）的 bionic 链接器（linker/linker.cpp，android-4.4.4_r1）解析符号时
#   只查 somain / 自身 / LD_PRELOAD / 自身 DT_NEEDED 直接列出的库，没有跨库全局命名空间；
#   即使先 System.loadLibrary("api19shim") 加载了垫片，随后 dlopen 的 libmpv.so 也找不到
#   垫片导出的 sigfillset / ppoll / mmap64 / wcstoll 等符号（实测报 cannot locate symbol）。
#   所以只能给 media_kit 预编译库副本本身的动态段增加一条 DT_NEEDED: libapi19shim.so。
#
# 约束：
#   - 只改构建中间产物里的副本，绝不碰 ~/.pub-cache / gradle 缓存 / 原始 jar；
#   - libapi19shim.so 必须是 PiliPala 自己编译的（android/app/src/main/cpp/api19_shim）；
#   - 只处理 armeabi-v7a（API19 设备为 ARM 32 位）；其它 ABI 的预编译库不动；
#   - 幂等：已经有 libapi19shim.so 依赖的库跳过。
set -e

if [ $# -lt 1 ]; then
    echo "usage: $0 <lib-dir> [lib-dir ...]" >&2
    exit 2
fi

PATCHELF=${PATCHELF:-patchelf}
NDK=${ANDROID_NDK_HOME:-/Volumes/data/AndroidSDK/ndk/27.0.12077973}
READELF="$NDK/toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-readelf"
SHIM_NAME="libapi19shim.so"

for DIR in "$@"; do
    if [ ! -d "$DIR" ]; then
        echo "skip (not a directory): $DIR" >&2
        continue
    fi
    for NAME in libmpv.so libmediakitandroidhelper.so libmedia_kit_native_event_loop.so; do
        LIB="$DIR/$NAME"
        [ -f "$LIB" ] || continue
        if "$READELF" -d "$LIB" 2>/dev/null | grep -q "NEEDED.*\[$SHIM_NAME\]"; then
            echo "already patched: $LIB"
            continue
        fi
        "$PATCHELF" --add-needed "$SHIM_NAME" "$LIB"
        # 必须保留 SysV 哈希表（API19 链接器 soinfo_elf_lookup 只读 DT_HASH，不读 GNU_HASH）
        if ! "$READELF" -d "$LIB" | grep -q "(HASH)"; then
            echo "error: $LIB lost DT_HASH after patchelf" >&2
            exit 1
        fi
        echo "patched: $LIB"
    done
done
