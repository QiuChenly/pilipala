/*
 * API19 兼容垫片库（libapi19shim.so）
 *
 * 背景：
 *   PiliPala 通过 media_kit（media_kit_libs_android_video 1.3.6）打包的 libmpv.so、
 *   libmediakitandroidhelper.so 是按 Android 5.0+（API21+）的 bionic 链接的，
 *   引用了若干 API19（Android 4.4.4 / MIUI V5）上尚不存在或尚未导出的 libc 符号：
 *
 *   libmpv.so 缺失（12 个）：
 *     __libc_current_sigrtmax, atof, freelocale, mmap64, newlocale, ppoll,
 *     rand, rand_r, sigemptyset, sigfillset, strtof, uselocale
 *   libmediakitandroidhelper.so 缺失（3 个）：
 *     wcstof, wcstoll, wcstoull
 *
 *   上游预编译 .so 无法重新链接（也不允许改上游产物），因此本库作为“垫片”
 *   随 APK 打包，并在构建时由 tools/patch_native_libs_api19.sh 给 libmpv.so 等
 *   补上 DT_NEEDED=libapi19shim.so，让 API19 链接器在解析依赖时能找到这里导出的符号。
 *   注意：Android 4.4 的 bionic 链接器并没有跨库全局命名空间，仅先 System.loadLibrary
 *   加载垫片并不能让 dlopen 的 libmpv.so 解析到这些符号，必须注入 DT_NEEDED。
 *
 * 约束：
 *   本库只能调用 API19 设备 libc/libm/libdl 中真实存在的符号；构建后须用
 *   llvm-readelf 对照设备拉取的 /system/lib 下的系统库做一次未定义符号检查。
 *   所有函数都按 C locale 语义实现（API19 bionic 只有 C locale）。
 */

#include <errno.h>
#include <limits.h>
#include <locale.h>
#include <poll.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>
#include <wchar.h>

/* =========================================================================
 * 信号集相关（libmpv / ffmpeg 线程初始化时调用）
 * ========================================================================= */

/*
 * sigemptyset：清空信号集。
 * API19（LP32）的 sigset_t 是 32 位无符号长整型，直接清零即可（全 0 代表空集）。
 */
int sigemptyset(sigset_t* set) {
    if (set == NULL) {
        errno = EINVAL;
        return -1;
    }
    memset(set, 0, sizeof(sigset_t));
    return 0;
}

/*
 * sigfillset：填充全部信号位。
 * 与 sigemptyset 对称，把整个 sigset_t（32 位）置为全 1。
 */
int sigfillset(sigset_t* set) {
    if (set == NULL) {
        errno = EINVAL;
        return -1;
    }
    memset(set, 0xff, sizeof(sigset_t));
    return 0;
}

/*
 * __libc_current_sigrtmax：返回实时信号编号上限。
 * bionic 的 __SIGRTMAX 为 64（内核 _NSIG=65，实时信号 32..64），
 * 与 API21+ bionic 的实现返回值一致。
 */
int __libc_current_sigrtmax(void) {
    return 64;
}

/* =========================================================================
 * 随机数（libmpv 的 playlist/url 随机选择等会用到）
 * ========================================================================= */

/*
 * rand_r：POSIX 给出的标准线性同余实现，结果范围 [0, 32767]。
 * 若 seed 为空指针，无可用的状态，直接返回 0。
 */
int rand_r(unsigned int* seed) {
    if (seed == NULL) {
        return 0;
    }
    *seed = (*seed * 1103515245u) + 12345u;
    return (int)((*seed / 65536u) % 32768u);
}

/*
 * rand：无状态版的随机数，内部维护一个全局种子。
 * 4.4 上没有 rand()，这里复用 rand_r 的 LCG；单线程/低并发调用足够。
 */
int rand(void) {
    static unsigned int g_rand_seed = 1u;
    return rand_r(&g_rand_seed);
}

/* =========================================================================
 * 数值解析（libmpv / ffmpeg 解析配置与媒体元数据时调用）
 * ========================================================================= */

/*
 * atof：把字符串转成 double；等价于 strtod(nptr, NULL)，API19 已有 strtod。
 */
double atof(const char* nptr) {
    return strtod(nptr, NULL);
}

/*
 * strtof：把字符串转成 float。
 * API19 没有 strtof，用已有的 strtod 求值后截断为单精度；
 * endptr 语义原样委托给 strtod。
 */
float strtof(const char* nptr, char** endptr) {
    return (float)strtod(nptr, endptr);
}

/*
 * wcs_to_ascii_buf：把宽字符串前 buf_size-1 个字符按 1:1 映射进窄字符缓冲区。
 * 数字、正负号、空白、0x 前缀都是 ASCII，宽字符与字节一一对应，
 * 这样 strtoll/strtoull 消费的字节数就能直接换回原宽字符串的字符偏移。
 * 遇到非 ASCII 宽字符时写入 0x01（不可能出现在数字里），让解析在此停止。
 */
static void wcs_to_ascii_buf(const wchar_t* src, char* buf, size_t buf_size) {
    size_t n = 0;
    while (n + 1 < buf_size && src[n] != L'\0') {
        wchar_t c = src[n];
        buf[n] = (c >= 0 && c < 128) ? (char)c : '\x01';
        n++;
    }
    buf[n] = '\0';
}

/*
 * wcstoll：宽字符串转 long long。
 * API19 没有 wcstoll；先做 1:1 的 ASCII 映射，再交给已有的 strtoll 解析，
 * 最后把 endptr 按已消费字节数换算回原宽字符串中的位置。
 */
long long wcstoll(const wchar_t* nptr, wchar_t** endptr, int base) {
    char buf[256];
    wcs_to_ascii_buf(nptr, buf, sizeof(buf));
    char* end = NULL;
    long long value = strtoll(buf, &end, base);
    if (endptr != NULL) {
        *endptr = (wchar_t*)(nptr + (end - buf));
    }
    return value;
}

/*
 * wcstoull：宽字符串转 unsigned long long。
 * 实现方式同 wcstoll，委托给 API19 已有的 strtoull。
 */
unsigned long long wcstoull(const wchar_t* nptr, wchar_t** endptr, int base) {
    char buf[256];
    wcs_to_ascii_buf(nptr, buf, sizeof(buf));
    char* end = NULL;
    unsigned long long value = strtoull(buf, &end, base);
    if (endptr != NULL) {
        *endptr = (wchar_t*)(nptr + (end - buf));
    }
    return value;
}

/*
 * wcstof：宽字符串转 float。
 * API19 已有 wcstod（按宽字符语义返回 double），求值后截断成 float，
 * endptr 语义直接沿用 wcstod。
 */
float wcstof(const wchar_t* nptr, wchar_t** endptr) {
    return (float)wcstod(nptr, endptr);
}

/* =========================================================================
 * locale 相关（libmpv 里依赖 locale_t 的代码调用）
 * ========================================================================= */

/*
 * 占位 locale 的存储。NDK 头文件里 locale_t 是 struct __locale_t* 不透明指针，
 * 本垫片所有 *_l 语义都等同于 C locale，不需要真实数据，只要返回非空句柄即可。
 */
static char g_dummy_locale_storage[16];

/*
 * newlocale：创建一个 locale 句柄。
 * 忽略 category_mask / locale_name（API19 只有 C locale）；
 * 若传入了已有 base（and 不是全局占位值）则直接返还 base，否则返回静态占位句柄。
 */
locale_t newlocale(int category_mask, const char* locale_name, locale_t base) {
    (void)category_mask;
    (void)locale_name;
    if (base != (locale_t)0 && base != LC_GLOBAL_LOCALE) {
        return base;
    }
    return (locale_t)g_dummy_locale_storage;
}

/*
 * freelocale：释放 locale 句柄。
 * 句柄是静态存储或调用方传入的 base，这里只需空实现，不做真正释放。
 */
void freelocale(locale_t locale) {
    (void)locale;
}

/*
 * uselocale：设置/查询当前线程 locale。
 * - locale == (locale_t)0：只查询当前 locale；
 * - locale == LC_GLOBAL_LOCALE：切回全局（C）locale；
 * - 其他：设置为传入句柄。
 * 返回值都是调用前的当前 locale（全局时为 LC_GLOBAL_LOCALE）。
 * 为避开 API19 上 TLS 访问模型的复杂性，这里用一个静态变量记录。
 */
locale_t uselocale(locale_t locale) {
    static locale_t g_current_locale = (locale_t)0; /* 0 代表全局/C locale */
    locale_t old = (g_current_locale == (locale_t)0) ? LC_GLOBAL_LOCALE : g_current_locale;
    if (locale == (locale_t)0) {
        return old;
    }
    if (locale == LC_GLOBAL_LOCALE) {
        g_current_locale = (locale_t)0;
    } else {
        g_current_locale = locale;
    }
    return old;
}

/* =========================================================================
 * 多路复用与内存映射
 * ========================================================================= */

/*
 * ppoll：带超时（纳秒精度）的 poll。
 * API19 没有 ppoll；用已有的 poll() 实现：
 *   - 超时从 timespec 向上取整换算成毫秒（0 < nsec < 1ms 时不能算成 0 导致忙轮询）；
 *   - 若传入 sigmask，则在 poll 前用 pthread_sigmask 临时设置，返回后恢复原掩码。
 */
int ppoll(struct pollfd* fds, nfds_t nfds, const struct timespec* tmo_p, const sigset_t* sigmask) {
    int timeout_ms = -1;
    if (tmo_p != NULL) {
        if (tmo_p->tv_sec < 0 || tmo_p->tv_nsec < 0 || tmo_p->tv_nsec >= 1000000000L) {
            errno = EINVAL;
            return -1;
        }
        long long ms = (long long)tmo_p->tv_sec * 1000LL +
                       ((long long)tmo_p->tv_nsec + 999999LL) / 1000000LL;
        timeout_ms = (ms > INT_MAX) ? INT_MAX : (int)ms;
    }

    sigset_t old_mask;
    int mask_changed = 0;
    if (sigmask != NULL) {
        if (pthread_sigmask(SIG_SETMASK, sigmask, &old_mask) == 0) {
            mask_changed = 1;
        }
    }

    int ret = poll(fds, nfds, timeout_ms);
    int saved_errno = errno;

    if (mask_changed) {
        pthread_sigmask(SIG_SETMASK, &old_mask, NULL);
    }
    errno = saved_errno;
    return ret;
}

/*
 * mmap64：带 64 位文件偏移的 mmap。
 * API19 只有 32 位 off_t 的 mmap()：
 *   - 偏移非页对齐或为负：按 mmap64 语义返回 EINVAL；
 *   - 偏移 <= 2GiB-1：直接调用 API19 的 mmap()；
 *   - 更大的页对齐偏移：绕过 off_t 限制直接发 mmap2 系统调用（ARM EABI 号 192），
 *     以“页数”作为最后一个参数（32 位）。
 */
void* mmap64(void* addr, size_t length, int prot, int flags, int fd, off64_t offset) {
    if (offset < 0 || (offset & 4095) != 0) {
        errno = EINVAL;
        return MAP_FAILED;
    }
    if (offset <= 0x7fffffffLL) {
        return mmap(addr, length, prot, flags, fd, (off_t)offset);
    }

    unsigned long long pgoff = (unsigned long long)offset >> 12;
    if (pgoff > 0xffffffffULL) {
        errno = EOVERFLOW;
        return MAP_FAILED;
    }
#ifndef __NR_mmap2
#define __NR_mmap2 192
#endif
    long ret = syscall(__NR_mmap2, addr, length, (long)prot, (long)flags, (long)fd, (long)pgoff);
    if (ret == -1) {
        return MAP_FAILED;
    }
    return (void*)ret;
}
