package com.adfayafathinarya.xboost

import android.os.SystemClock
import java.io.File

/**
 * Pembacaan CPU tanpa root dan tanpa Shizuku.
 *
 * 1. /proc/stat (beban asli) - dipakai kalau HP mengizinkan (Android 8+ biasanya menolak).
 * 2. Kalau ditolak: perkiraan dari kecepatan clock tiap core
 *    (/sys/devices/system/cpu/cpuN/cpufreq). Governor menaikkan clock saat beban naik,
 *    jadi angkanya cukup mewakili beban CPU, tapi tetap perkiraan, bukan angka asli.
 * Kalau dua-duanya tidak terbaca di HP tertentu, hasilnya -1 (tampil "--").
 */
object Metrics {
    private var prevTotal = 0L
    private var prevIdle = 0L
    private var lastCpu = -1
    private var lastAt = 0L
    private var statWorks = true

    @Synchronized
    fun cpu(): Int {
        val now = SystemClock.elapsedRealtime()
        if (now - lastAt < 700) return lastCpu
        lastAt = now
        var v = if (statWorks) fromStat() else -1
        if (v < 0) v = fromFreq()
        lastCpu = v
        return v
    }

    private fun fromStat(): Int {
        try {
            val line = File("/proc/stat").bufferedReader().use { it.readLine() }
            if (line == null) {
                statWorks = false
                return -1
            }
            val p = line.trim().split(Regex("\\s+")).drop(1).mapNotNull { it.toLongOrNull() }
            if (p.size < 5) {
                statWorks = false
                return -1
            }
            val idle = p[3] + p[4]
            val total = p.sum()
            val first = prevTotal == 0L
            val dT = total - prevTotal
            val dI = idle - prevIdle
            prevTotal = total
            prevIdle = idle
            if (first || dT <= 0) return -1
            return ((dT - dI) * 100 / dT).toInt().coerceIn(0, 100)
        } catch (_: Throwable) {
            statWorks = false
            return -1
        }
    }

    private fun readInt(f: File): Int? = try {
        f.readText().trim().toIntOrNull()
    } catch (_: Throwable) {
        null
    }

    private fun fromFreq(): Int {
        val dirs = try {
            File("/sys/devices/system/cpu").listFiles { f -> f.name.matches(Regex("cpu\\d+")) }
        } catch (_: Throwable) {
            null
        } ?: return -1
        var sum = 0.0
        var n = 0
        for (d in dirs) {
            val cur = readInt(File(d, "cpufreq/scaling_cur_freq")) ?: continue
            val max = readInt(File(d, "cpufreq/cpuinfo_max_freq")) ?: continue
            val min = readInt(File(d, "cpufreq/cpuinfo_min_freq")) ?: 0
            if (max <= min) continue
            sum += ((cur - min).toDouble() / (max - min)).coerceIn(0.0, 1.0)
            n++
        }
        return if (n == 0) -1 else (sum / n * 100).toInt().coerceIn(0, 100)
    }
}
