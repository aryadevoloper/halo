package com.adfayafathinarya.xboost

import android.app.ActivityManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.os.BatteryManager
import android.hardware.display.DisplayManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.app.usage.UsageStatsManager
import android.os.Environment
import android.os.StatFs
import java.util.Calendar
import android.os.Build
import android.provider.Settings
import java.io.ByteArrayOutputStream

object Booster {

    fun stats(ctx: Context): Map<String, Any> {
        val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val mi = ActivityManager.MemoryInfo()
        am.getMemoryInfo(mi)
        val b = ctx.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val level = b?.getIntExtra(BatteryManager.EXTRA_LEVEL, 0) ?: 0
        val scale = b?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
        val temp = (b?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) ?: 0) / 10.0
        val status = b?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
        val charging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL
        var romFree = 0.0
        var romTotal = 0.0
        try {
            val sf = StatFs(Environment.getDataDirectory().path)
            romFree = sf.availableBytes / 1073741824.0
            romTotal = sf.totalBytes / 1073741824.0
        } catch (_: Exception) {
        }
        val hz = try {
            (ctx.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager)
                .getDisplay(android.view.Display.DEFAULT_DISPLAY).refreshRate.toDouble()
        } catch (_: Throwable) {
            0.0
        }
        return mapOf(
            "totalMb" to (mi.totalMem / 1048576L),
            "availMb" to (mi.availMem / 1048576L),
            "battery" to (if (scale > 0) level * 100 / scale else level),
            "charging" to charging,
            "tempC" to temp,
            "cpu" to Metrics.cpu(),
            "hz" to hz,
            "net" to netLabel(ctx),
            "romFreeGb" to romFree,
            "romTotalGb" to romTotal
        )
    }

    /** Label jaringan: Kuat / Sedang / Lemah (Wi-Fi), Seluler, atau Offline. */
    private fun netLabel(ctx: Context): String {
        return try {
            val cm = ctx.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
            val caps = cm.getNetworkCapabilities(cm.activeNetwork) ?: return "Offline"
            when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> {
                    if (Build.VERSION.SDK_INT >= 29) {
                        val dbm = caps.signalStrength
                        when {
                            dbm == Int.MIN_VALUE -> "Wi-Fi"
                            dbm >= -60 -> "Kuat"
                            dbm >= -75 -> "Sedang"
                            else -> "Lemah"
                        }
                    } else "Wi-Fi"
                }
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "Seluler"
                else -> "Online"
            }
        } catch (_: Throwable) {
            "Online"
        }
    }

    /** Lama game dibuka hari ini (detik). Butuh izin akses penggunaan; kalau belum, 0. */
    fun playTimeSec(ctx: Context, pkg: String): Long {
        return try {
            val usm = ctx.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
            val start = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            val m = usm.queryAndAggregateUsageStats(start, System.currentTimeMillis())
            (m[pkg]?.totalTimeInForeground ?: 0L) / 1000L
        } catch (_: Throwable) {
            0L
        }
    }

    fun availMb(ctx: Context): Long {
        val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val mi = ActivityManager.MemoryInfo()
        am.getMemoryInfo(mi)
        return mi.availMem / 1048576L
    }

    /**
     * Fokus ke game (tanpa root): tutup proses latar belakang aplikasi non-sistem
     * lewat killBackgroundProcesses. Launcher, keyboard, dan game itu sendiri dilewati.
     * Mengembalikan jumlah aplikasi yang dicoba ditutup.
     */
    fun cleanRam(ctx: Context, keep: String): Int {
        val pm = ctx.packageManager
        val skip = HashSet<String>().apply {
            add(ctx.packageName); add(keep)
            pm.resolveActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0)
                ?.activityInfo?.packageName?.let { add(it) }
            Settings.Secure.getString(ctx.contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)
                ?.substringBefore('/')?.let { add(it) }
        }
        val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        var n = 0
        for (a in pm.getInstalledApplications(0)) {
            if (a.packageName in skip) continue
            val system = (a.flags and ApplicationInfo.FLAG_SYSTEM) != 0 &&
                (a.flags and ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) == 0
            if (system) continue
            try {
                am.killBackgroundProcesses(a.packageName)
                n++
            } catch (_: Exception) {
            }
        }
        return n
    }

    fun enableDnd(ctx: Context): Boolean {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.isNotificationPolicyAccessGranted) return false
        val prefs = ctx.getSharedPreferences("xboost", Context.MODE_PRIVATE)
        if (!prefs.contains("prev_filter")) {
            prefs.edit().putInt("prev_filter", nm.currentInterruptionFilter).apply()
        }
        nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
        return true
    }

    fun restoreDnd(ctx: Context) {
        val prefs = ctx.getSharedPreferences("xboost", Context.MODE_PRIVATE)
        if (!prefs.contains("prev_filter")) return
        val prev = prefs.getInt("prev_filter", NotificationManager.INTERRUPTION_FILTER_ALL)
        prefs.edit().remove("prev_filter").apply()
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.isNotificationPolicyAccessGranted) {
            nm.setInterruptionFilter(
                if (prev == NotificationManager.INTERRUPTION_FILTER_UNKNOWN)
                    NotificationManager.INTERRUPTION_FILTER_ALL else prev
            )
        }
    }

    fun startOverlay(
        ctx: Context, pkg: String, keepAwake: Boolean, showView: Boolean,
        projCode: Int = 0, projData: Intent? = null
    ): Boolean {
        if (showView && !Settings.canDrawOverlays(ctx)) return false
        val i = Intent(ctx, OverlayService::class.java)
            .putExtra("pkg", pkg).putExtra("keepAwake", keepAwake).putExtra("showView", showView)
            .putExtra("resultCode", projCode)
        if (projData != null) i.putExtra("data", projData)
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) ctx.startForegroundService(i)
            else ctx.startService(i)
            true
        } catch (_: Exception) {
            false
        }
    }

    fun stopAll(ctx: Context) {
        ctx.stopService(Intent(ctx, OverlayService::class.java))
        restoreDnd(ctx)
    }

    fun launchApp(ctx: Context, pkg: String): Boolean {
        val i = ctx.packageManager.getLaunchIntentForPackage(pkg) ?: return false
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            ctx.startActivity(i); true
        } catch (_: Exception) {
            false
        }
    }

    fun listApps(ctx: Context): List<Map<String, Any?>> {
        val pm = ctx.packageManager
        val q = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val seen = HashSet<String>()
        val out = ArrayList<Map<String, Any?>>()
        for (ri in pm.queryIntentActivities(q, PackageManager.MATCH_ALL)) {
            val p = ri.activityInfo.packageName
            if (p == ctx.packageName || !seen.add(p)) continue
            val icon = try { png(ri.loadIcon(pm)) } catch (_: Exception) { null }
            out.add(mapOf("name" to ri.loadLabel(pm).toString(), "package" to p, "icon" to icon))
        }
        out.sortBy { (it["name"] as String).lowercase() }
        return out
    }

    private fun png(d: Drawable, size: Int = 96): ByteArray {
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        d.setBounds(0, 0, size, size)
        d.draw(c)
        val o = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.PNG, 100, o)
        return o.toByteArray()
    }
}

