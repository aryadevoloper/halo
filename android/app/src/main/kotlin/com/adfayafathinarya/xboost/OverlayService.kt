package com.adfayafathinarya.xboost

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.ImageSpan
import android.text.style.StyleSpan
import android.util.DisplayMetrics
import android.view.Gravity
import android.view.WindowManager
import android.widget.TextView
import java.util.Locale
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/**
 * Overlay merah di pojok kiri atas: CPU, RAM, suhu, baterai, FPS.
 * Tekan lama untuk menutup. Kalau akses penggunaan aktif, berhenti sendiri
 * setelah game ditinggalkan (± 8 detik).
 *
 * Tanpa root dan tanpa Shizuku:
 * - FPS: dihitung dari berapa kali layar memperbarui gambar tiap detik, lewat
 *   rekam layar resmi Android (MediaProjection) beresolusi sangat kecil. Gambar tidak
 *   disimpan atau dikirim ke mana pun, tiap frame langsung dibuang setelah dihitung.
 *   Perlu persetujuan "Mulai sekarang" dari pengguna setiap kali Mulai ditekan.
 * - CPU: lihat Metrics.kt.
 */
class OverlayService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var wm: WindowManager? = null
    private var view: TextView? = null
    private var gamePkg = ""
    private var seenGame = false
    private var away = 0
    private var lastFg: String? = null

    private val worker = Executors.newSingleThreadExecutor()

    // --- penghitung FPS ---
    private val frames = AtomicInteger(0)
    private var lastFpsAt = 0L
    private var fpsOn = false
    private var projection: MediaProjection? = null
    private var vdisplay: VirtualDisplay? = null
    private var reader: ImageReader? = null
    private var capThread: HandlerThread? = null

    private val tick = object : Runnable {
        override fun run() {
            val fps = sampleFps()
            worker.execute {
                val st = try { Booster.stats(this@OverlayService) } catch (_: Exception) { null }
                if (st != null) handler.post { render(st, fps) }
            }
            checkForeground()
            handler.postDelayed(this, 1000)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    @Suppress("DEPRECATION")
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        gamePkg = intent?.getStringExtra("pkg") ?: ""
        val keepAwake = intent?.getBooleanExtra("keepAwake", true) ?: true
        val showView = intent?.getBooleanExtra("showView", true) ?: true
        val code = intent?.getIntExtra("resultCode", 0) ?: 0
        val data: Intent? = intent?.getParcelableExtra("data")
        val hasProj = code == Activity.RESULT_OK && data != null

        startAsForeground(hasProj)
        if (showView) {
            if (Settings.canDrawOverlays(this)) addOverlay(keepAwake) else stopSelf()
        }
        stopCapture()
        if (hasProj && showView) startCapture(code, data!!)

        handler.removeCallbacks(tick)
        handler.post(tick)
        return START_NOT_STICKY
    }

    private fun startAsForeground(withProjection: Boolean) {
        val chId = "xboost_overlay"
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(chId, "XBoost", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val n = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            Notification.Builder(this, chId) else @Suppress("DEPRECATION") Notification.Builder(this)
        val notif = n.setContentTitle("XBoost aktif")
            .setContentText("Fokus game aktif")
            .setSmallIcon(applicationInfo.icon)
            .setOngoing(true)
            .build()
        when {
            Build.VERSION.SDK_INT >= 34 -> {
                var type = ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                if (withProjection) type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
                startForeground(77, notif, type)
            }
            Build.VERSION.SDK_INT >= 29 && withProjection ->
                startForeground(77, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
            else -> startForeground(77, notif)
        }
    }

    // ---------------------------------------------------------------- FPS

    private fun startCapture(code: Int, data: Intent) {
        try {
            val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val p = mpm.getMediaProjection(code, data) ?: return
            val th = HandlerThread("xboost-fps").also { it.start() }
            val h = Handler(th.looper)
            // Wajib didaftarkan sebelum membuat VirtualDisplay (Android 14+)
            p.registerCallback(object : MediaProjection.Callback() {
                override fun onStop() {
                    handler.post { stopCapture() }
                }
            }, h)

            val m = DisplayMetrics()
            @Suppress("DEPRECATION")
            (getSystemService(Context.WINDOW_SERVICE) as WindowManager).defaultDisplay.getRealMetrics(m)
            // Resolusi sangat kecil (sisi pendek 128 px) supaya hampir tidak membebani HP.
            val scale = 128f / minOf(m.widthPixels, m.heightPixels)
            val cw = maxOf(2, (m.widthPixels * scale).toInt())
            val ch = maxOf(2, (m.heightPixels * scale).toInt())

            val ir = ImageReader.newInstance(cw, ch, PixelFormat.RGBA_8888, 3)
            ir.setOnImageAvailableListener({ r ->
                try {
                    while (true) {
                        val img = r.acquireNextImage() ?: break
                        img.close() // gambar langsung dibuang, hanya dihitung
                        frames.incrementAndGet()
                    }
                } catch (_: Throwable) {
                }
            }, h)

            val vd = p.createVirtualDisplay(
                "xboost-fps", cw, ch, m.densityDpi,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                ir.surface, null, null
            )
            projection = p
            capThread = th
            reader = ir
            vdisplay = vd
            frames.set(0)
            lastFpsAt = SystemClock.elapsedRealtime()
            fpsOn = true
        } catch (_: Throwable) {
            stopCapture()
        }
    }

    private fun stopCapture() {
        fpsOn = false
        try { vdisplay?.release() } catch (_: Throwable) {}
        try { reader?.close() } catch (_: Throwable) {}
        try { projection?.stop() } catch (_: Throwable) {}
        try { capThread?.quitSafely() } catch (_: Throwable) {}
        vdisplay = null
        reader = null
        projection = null
        capThread = null
    }

    /** FPS = jumlah pembaruan layar sejak pembacaan terakhir, dibagi waktunya. -1 kalau tidak aktif. */
    private fun sampleFps(): Int {
        if (!fpsOn) return -1
        val now = SystemClock.elapsedRealtime()
        val dt = now - lastFpsAt
        if (dt <= 0) return -1
        lastFpsAt = now
        val n = frames.getAndSet(0)
        return Math.round(n * 1000f / dt).coerceIn(0, 240)
    }

    // ------------------------------------------------------------ Overlay

    private fun addOverlay(keepAwake: Boolean) {
        if (view != null) return
        val tv = TextView(this).apply {
            setTextColor(Color.WHITE)
            textSize = 12f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setPadding(28, 8, 28, 8)
            background = GradientDrawable().apply {
                cornerRadius = 40f
                setColor(Color.parseColor("#CC0A0305"))
                setStroke(2, Color.parseColor("#99FF1E2D"))
            }
            setOnLongClickListener { stopSelf(); true }
        }
        var flags = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS
        if (keepAwake) flags = flags or WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            flags,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = 24
            y = 24
        }
        wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        try {
            wm?.addView(tv, lp)
            view = tv
        } catch (_: Exception) {
            stopSelf()
        }
    }

    private fun SpannableStringBuilder.part(text: String, color: Int, bold: Boolean = false) {
        val start = length
        append(text)
        setSpan(ForegroundColorSpan(color), start, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        if (bold) setSpan(StyleSpan(Typeface.BOLD), start, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
    }

    private fun SpannableStringBuilder.icon(d: android.graphics.drawable.Drawable) {
        val start = length
        append(" ")
        setSpan(ImageSpan(d, ImageSpan.ALIGN_BOTTOM), start, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
    }

    /** Gaya sama seperti layar utama: ikon kecil + angka. CPU, RAM, suhu, baterai, FPS. */
    private fun render(s: Map<String, Any>, fps: Int) {
        val v = view ?: return
        val total = (s["totalMb"] as Long).toDouble()
        val avail = (s["availMb"] as Long).toDouble()
        val ramUsed = if (total > 0) ((total - avail) / total * 100).toInt() else 0
        val cpu = s["cpu"] as Int
        val temp = s["tempC"] as Double
        val bat = s["battery"] as Int
        val hot = temp >= 42
        val lowBat = bat <= 15
        val warn = Color.parseColor("#FFB300")
        val sb = SpannableStringBuilder()
        sb.icon(OverlayIcons.chip(this, "CPU"))
        sb.part(if (cpu >= 0) " $cpu %" else " --", Color.WHITE, true)
        sb.part("   ", Color.WHITE)
        sb.icon(OverlayIcons.chip(this, "RAM"))
        sb.part(" $ramUsed %", Color.WHITE, true)
        sb.part("   ", Color.WHITE)
        sb.icon(OverlayIcons.thermo(this, if (hot) warn else Color.WHITE))
        sb.part(String.format(Locale.US, " %.0f °C", temp), if (hot) warn else Color.WHITE, true)
        sb.part("   ", Color.WHITE)
        sb.icon(OverlayIcons.battery(this, bat, if (lowBat) warn else Color.WHITE))
        sb.part(" $bat %", if (lowBat) warn else Color.WHITE, true)
        sb.part("   ", Color.WHITE)
        sb.icon(OverlayIcons.chip(this, "FPS"))
        sb.part(if (fps >= 0) " $fps" else " 0", Color.WHITE, true)
        v.text = sb
    }

    private fun checkForeground() {
        if (Perms.status(this)["usage"] != true) return
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val now = System.currentTimeMillis()
        val ev = usm.queryEvents(now - 10_000, now)
        val e = UsageEvents.Event()
        while (ev.hasNextEvent()) {
            ev.getNextEvent(e)
            @Suppress("DEPRECATION")
            if (e.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND) lastFg = e.packageName
        }
        val fg = lastFg ?: return
        if (fg == gamePkg) {
            seenGame = true
            away = 0
        } else if (seenGame) {
            away++
            if (away >= 8) stopSelf()
        }
    }

    override fun onDestroy() {
        handler.removeCallbacks(tick)
        stopCapture()
        worker.shutdownNow()
        try { view?.let { wm?.removeView(it) } } catch (_: Exception) {}
        view = null
        Booster.restoreDnd(this)
        super.onDestroy()
    }
}
