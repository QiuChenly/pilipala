package com.guozhigq.pilipala

import android.content.Context
import androidx.multidex.MultiDex
import androidx.multidex.MultiDexApplication

/**
 * API19 移植：Android 4.4 的 Dalvik 不会自动加载 APK 里的 classes2.dex/classes3.dex
 * （framework 的 DexPathList 只把 APK 当单个 zip element 处理），
 * 必须在 attachBaseContext 最早期调用 MultiDex.install 解压并挂载附加 dex，
 * 否则 second dex 中的类（如 flutter_mailer 的 Provider）在启动阶段即 ClassNotFoundException。
 *
 * 上游 flutter 模板默认 android:name="${applicationName}" 解析为 android.app.Application，
 * 这里改为 MultiDexApplication 并在 attachBaseContext 最早期安装 multidex。
 */
class PiliPalaApplication : MultiDexApplication() {
    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
        MultiDex.install(this)
        // API19 移植：先行加载 API19 兼容垫片 libapi19shim.so，导出 API21+ 才有的
        // libc/libm 符号（sigemptyset/sigfillset/ppoll/mmap64/wcstoll 等）。
        // 符号解析机制是构建时给 libmpv.so 等补的 DT_NEEDED=libapi19shim.so
        // （见 android/tools/patch_native_libs_api19.sh），这里只是保证垫片尽早映射。
        // 加载失败时仅在日志里记录，不影响不依赖播放器的功能。
        try {
            System.loadLibrary("api19shim")
        } catch (e: Throwable) {
            android.util.Log.w("PiliPala", "API19: load libapi19shim.so failed: $e")
        }
    }
}
