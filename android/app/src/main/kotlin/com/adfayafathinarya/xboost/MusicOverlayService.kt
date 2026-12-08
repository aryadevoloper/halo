package com.adfayafathinarya.xboost

import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.view.inputmethod.EditorInfo
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import io.flutter.plugin.common.MethodChannel

/**
 * Dua jendela mengambang untuk musik:
 * 1) Logo musik (bisa digeser). Muncul saat XBoost ditinggalkan. Klik = panel musik kecil
 *    (cari lagu, ganti lagu, putar/jeda).
 * 2) Lirik berjalan: teks saja tanpa latar, tidak bisa disentuh, jadi tidak mengganggu game.
 * Pencarian & pemutaran sebenarnya dikerjakan di sisi Flutter; di sini hanya tampilan.
 */
class MusicOverlayService : Service() {

    companion object {
        var instance: MusicOverlayService? = null
        var channel: MethodChannel? = null

        var bubbleOn = false
        var lyricsOn = false
        var appVisible = true
        var title = ""
        var artist = ""
        var playing = false
        var lyric = ""
        var results: List<Pair<String, String>> = emptyList()

        fun configure(ctx: Context, bubble: Boolean, lyrics: Boolean) {
            bubbleOn = bubble
            lyricsOn = lyrics
            if (!bubble && !lyrics) {
                instance?.removeAll()
                ctx.stopService(Intent(ctx, MusicOverlayService::class.java))
                return
            }
            if (instance == null) {
                try { ctx.startService(Intent(ctx, MusicOverlayService::class.java)) } catch (_: Exception) {}
            } else {
                instance?.refresh()
            }
        }

        fun setVisible(v: Boolean) { appVisible = v; instance?.refresh() }
        fun setState(t: String, a: String, p: Boolean) {
            title = t; artist = a; playing = p; instance?.updatePanel()
        }
        fun pushLyric(t: String) { lyric = t; instance?.refresh() }
        fun pushResults(r: List<Pair<String, String>>) { results = r; instance?.updateResults() }
    }

    private var wm: WindowManager? = null
    private var bubble: TextView? = null
    private var bubbleLp: WindowManager.LayoutParams? = null
    private var panel: PanelLayout? = null
    private var lyricView: TextView? = null

    // isi panel
    private var tvTitle: TextView? = null
    private var tvArtist: TextView? = null
    private var tvPlay: TextView? = null
    private var etSearch: EditText? = null
    private var listBox: LinearLayout? = null

    private fun dp(v: Float) = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_DIP, v, resources.displayMetrics).toInt()

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        instance = this
        wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        refresh()
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        removeAll()
        if (instance === this) instance = null
        super.onDestroy()
    }

    private fun canDraw() = Settings.canDrawOverlays(this)

    private fun overlayType() =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE

    // ------------------------------------------------------------ atur tampilan

    fun refresh() {
        if (!canDraw()) { removeAll(); return }

        // aplikasi di layar: sembunyikan semuanya
        if (appVisible) {
            closePanel()
            removeBubble()
            removeLyric()
            return
        }
        if (bubbleOn) { if (panel == null) showBubble() } else { closePanel(); removeBubble() }
        if (lyricsOn && lyric.isNotBlank()) showLyric(lyric) else removeLyric()
    }

    fun removeAll() {
        closePanel(); removeBubble(); removeLyric()
    }

    // ------------------------------------------------------------------ logo

    private fun showBubble() {
        if (bubble != null) return
        val size = dp(52f)
        val tv = TextView(this).apply {
            text = "♪"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 26f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#E6B0000F"))
                setStroke(dp(2f), Color.parseColor("#FFFF4D5A"))
            }
        }
        val lp = WindowManager.LayoutParams(
            size, size, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            val m = resources.displayMetrics
            x = m.widthPixels - size - dp(12f)
            y = dp(120f)
        }
        var sx = 0f; var sy = 0f; var ox = 0; var oy = 0; var moved = false
        tv.setOnTouchListener { v, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> {
                    sx = e.rawX; sy = e.rawY; ox = lp.x; oy = lp.y; moved = false; true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (e.rawX - sx).toInt(); val dy = (e.rawY - sy).toInt()
                    if (Math.abs(dx) > dp(6f) || Math.abs(dy) > dp(6f)) moved = true
                    if (moved) {
                        lp.x = ox + dx; lp.y = oy + dy
                        try { wm?.updateViewLayout(v, lp) } catch (_: Exception) {}
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved) openPanel()
                    true
                }
                else -> false
            }
        }
        try {
            wm?.addView(tv, lp)
            bubble = tv
            bubbleLp = lp
        } catch (_: Exception) {}
    }

    private fun removeBubble() {
        try { bubble?.let { wm?.removeView(it) } } catch (_: Exception) {}
        bubble = null
    }

    // ----------------------------------------------------------------- panel

    /** LinearLayout yang menangkap tombol Kembali untuk menutup panel. */
    private inner class PanelLayout(ctx: Context) : LinearLayout(ctx) {
        override fun dispatchKeyEvent(event: KeyEvent): Boolean {
            if (event.keyCode == KeyEvent.KEYCODE_BACK && event.action == KeyEvent.ACTION_UP) {
                closePanel(); refresh(); return true
            }
            return super.dispatchKeyEvent(event)
        }
    }

    private fun label(text: String, sp: Float, color: Int, bold: Boolean = false) =
        TextView(this).apply {
            this.text = text
            setTextColor(color)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, sp)
            if (bold) typeface = Typeface.DEFAULT_BOLD
        }

    private fun send(cmd: String, extra: Map<String, Any> = emptyMap()) {
        try { channel?.invokeMethod("cmd", mapOf<String, Any>("cmd" to cmd) + extra) } catch (_: Exception) {}
    }

    private fun openPanel() {
        if (panel != null) return
        removeBubble()
        val white = Color.WHITE
        val dim = Color.parseColor("#C9AEB3")

        val root = PanelLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14f), dp(12f), dp(14f), dp(12f))
            background = GradientDrawable().apply {
                cornerRadius = dp(18f).toFloat()
                setColor(Color.parseColor("#F20A0305"))
                setStroke(dp(1.5f), Color.parseColor("#FFFF1E2D"))
            }
        }

        // header
        val header = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        header.addView(label("Musik", 16f, white, true), LinearLayout.LayoutParams(0, -2, 1f))
        val open = label("Buka", 13f, Color.parseColor("#FFFF4D5A"), true).apply {
            setPadding(dp(10f), dp(4f), dp(10f), dp(4f))
            setOnClickListener { openApp() }
        }
        val close = label("✕", 18f, white, true).apply {
            setPadding(dp(10f), dp(2f), dp(4f), dp(2f))
            setOnClickListener { closePanel(); refresh() }
        }
        header.addView(open); header.addView(close)
        root.addView(header)

        // lagu sekarang
        tvTitle = label("", 14f, white, true).apply {
            maxLines = 1; ellipsize = TextUtils.TruncateAt.END
        }
        tvArtist = label("", 12f, dim).apply { maxLines = 1; ellipsize = TextUtils.TruncateAt.END }
        root.addView(tvTitle); root.addView(tvArtist)

        // kontrol
        val controls = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER }
        fun ctl(t: String, cmd: String): TextView = label(t, 20f, white, true).apply {
            gravity = Gravity.CENTER
            setPadding(0, dp(8f), 0, dp(8f))
            setOnClickListener { send(cmd) }
        }
        controls.addView(ctl("◀◀", "prev"), LinearLayout.LayoutParams(0, -2, 1f))
        tvPlay = ctl("▶", "toggle")
        controls.addView(tvPlay, LinearLayout.LayoutParams(0, -2, 1f))
        controls.addView(ctl("▶▶", "next"), LinearLayout.LayoutParams(0, -2, 1f))
        root.addView(controls)

        // cari
        val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        val et = EditText(this).apply {
            hint = "Cari lagu"
            setHintTextColor(dim)
            setTextColor(white)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            maxLines = 1
            setSingleLine(true)
            imeOptions = EditorInfo.IME_ACTION_SEARCH
            setPadding(dp(12f), dp(8f), dp(12f), dp(8f))
            background = GradientDrawable().apply {
                cornerRadius = dp(20f).toFloat()
                setColor(Color.parseColor("#FF2A1015"))
            }
            setOnEditorActionListener { v, actionId, _ ->
                if (actionId == EditorInfo.IME_ACTION_SEARCH) { doSearch(v.text.toString()); true } else false
            }
        }
        etSearch = et
        row.addView(et, LinearLayout.LayoutParams(0, -2, 1f))
        row.addView(label("Cari", 14f, Color.parseColor("#FFFF4D5A"), true).apply {
            setPadding(dp(12f), dp(6f), dp(4f), dp(6f))
            setOnClickListener { doSearch(et.text.toString()) }
        })
        root.addView(row, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(6f) })

        // hasil
        val box = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        listBox = box
        val sv = ScrollView(this).apply { addView(box) }
        root.addView(sv, LinearLayout.LayoutParams(-1, dp(210f)).apply { topMargin = dp(6f) })

        val lp = WindowManager.LayoutParams(
            minOf(dp(320f), (resources.displayMetrics.widthPixels * 0.92f).toInt()),
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.CENTER
            softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_PAN or
                WindowManager.LayoutParams.SOFT_INPUT_STATE_HIDDEN
        }
        try {
            wm?.addView(root, lp)
            panel = root
            updatePanel()
            updateResults()
        } catch (_: Exception) {
            panel = null
            refresh()
        }
    }

    private fun doSearch(q: String) {
        if (q.isBlank()) return
        listBox?.removeAllViews()
        listBox?.addView(label("Mencari…", 13f, Color.parseColor("#C9AEB3")).apply { setPadding(dp(4f), dp(8f), 0, 0) })
        send("search", mapOf("q" to q))
    }

    fun updatePanel() {
        tvTitle?.text = if (title.isEmpty()) "Belum ada lagu" else title
        tvArtist?.text = artist
        tvPlay?.text = if (playing) "II" else "▶"
    }

    fun updateResults() {
        val box = listBox ?: return
        box.removeAllViews()
        if (results.isEmpty()) {
            box.addView(label("Ketik judul lagu lalu tekan Cari.", 12f, Color.parseColor("#C9AEB3"))
                .apply { setPadding(dp(4f), dp(8f), 0, 0) })
            return
        }
        results.forEachIndexed { i, (t, a) ->
            val item = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(6f), dp(7f), dp(6f), dp(7f))
                setOnClickListener { send("playResult", mapOf("index" to i)) }
            }
            item.addView(label(t, 13f, Color.WHITE, true).apply { maxLines = 1; ellipsize = TextUtils.TruncateAt.END })
            item.addView(label(a, 11f, Color.parseColor("#C9AEB3")).apply { maxLines = 1; ellipsize = TextUtils.TruncateAt.END })
            box.addView(item)
        }
    }

    private fun closePanel() {
        try { panel?.let { wm?.removeView(it) } } catch (_: Exception) {}
        panel = null; tvTitle = null; tvArtist = null; tvPlay = null; etSearch = null; listBox = null
    }

    private fun openApp() {
        val i = packageManager.getLaunchIntentForPackage(packageName) ?: return
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        i.putExtra("route", "music")
        try { startActivity(i) } catch (_: Exception) {}
        closePanel()
    }

    // ----------------------------------------------------------------- lirik

    private fun showLyric(text: String) {
        val existing = lyricView
        if (existing != null) { existing.text = text; return }
        val tv = TextView(this).apply {
            this.text = text
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            maxLines = 2
            ellipsize = TextUtils.TruncateAt.END
            setShadowLayer(8f, 0f, 0f, Color.BLACK)
            // tanpa latar
            setBackgroundColor(Color.TRANSPARENT)
        }
        val lp = WindowManager.LayoutParams(
            (resources.displayMetrics.widthPixels * 0.8f).toInt(),
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayType(),
            // tidak bisa disentuh & tidak merebut fokus: sentuhan tembus ke game
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = dp(10f)
        }
        try {
            wm?.addView(tv, lp)
            lyricView = tv
        } catch (_: Exception) {}
    }

    private fun removeLyric() {
        try { lyricView?.let { wm?.removeView(it) } } catch (_: Exception) {}
        lyricView = null
    }
}
