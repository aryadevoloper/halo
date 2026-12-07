package com.adfayafathinarya.xboost

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable

/** Ikon kecil untuk overlay dalam game, mengikuti gaya foto referensi (chip CPU/RAM/FPS, termometer, baterai). */
object OverlayIcons {
    private const val PIN = "#FF4D5A"

    private fun make(ctx: Context, wDp: Float, hDp: Float, draw: (Canvas, Float, Float, Float) -> Unit): Drawable {
        val d = ctx.resources.displayMetrics.density
        val w = (wDp * d).toInt()
        val h = (hDp * d).toInt()
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        draw(Canvas(bmp), w.toFloat(), h.toFloat(), d)
        return BitmapDrawable(ctx.resources, bmp).apply { setBounds(0, 0, w, h) }
    }

    fun chip(ctx: Context, label: String): Drawable = make(ctx, 26f, 20f) { c, w, h, d ->
        val pin = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor(PIN); strokeWidth = 1.4f * d; strokeCap = Paint.Cap.ROUND
        }
        for (f in floatArrayOf(0.3f, 0.5f, 0.7f)) {
            c.drawLine(0f, h * f, 4 * d, h * f, pin)
            c.drawLine(w - 4 * d, h * f, w, h * f, pin)
            c.drawLine(w * f, 0f, w * f, 3 * d, pin)
            c.drawLine(w * f, h - 3 * d, w * f, h, pin)
        }
        val body = RectF(4 * d, 3 * d, w - 4 * d, h - 3 * d)
        val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#1A0508") }
        val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor(PIN); style = Paint.Style.STROKE; strokeWidth = 1.2f * d
        }
        c.drawRoundRect(body, 2.5f * d, 2.5f * d, fill)
        c.drawRoundRect(body, 2.5f * d, 2.5f * d, stroke)
        val tp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE; textSize = 6.5f * d; typeface = Typeface.DEFAULT_BOLD
            textAlign = Paint.Align.CENTER
        }
        c.drawText(label, w / 2, h / 2 + 2.3f * d, tp)
    }

    fun thermo(ctx: Context, color: Int): Drawable = make(ctx, 10f, 20f) { c, w, h, d ->
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color; style = Paint.Style.STROKE; strokeWidth = 1.5f * d
        }
        val f = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
        c.drawRoundRect(RectF(w / 2 - 2 * d, 1 * d, w / 2 + 2 * d, h - 6 * d), 2 * d, 2 * d, p)
        c.drawCircle(w / 2, h - 4.5f * d, 3.5f * d, f)
        c.drawRect(w / 2 - 0.8f * d, h * 0.35f, w / 2 + 0.8f * d, h - 6 * d, f)
    }

    fun battery(ctx: Context, level: Int, color: Int): Drawable = make(ctx, 12f, 20f) { c, w, h, d ->
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color; style = Paint.Style.STROKE; strokeWidth = 1.4f * d
        }
        val f = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
        c.drawRect(w / 2 - 2.5f * d, 0f, w / 2 + 2.5f * d, 2 * d, f)
        val body = RectF(1 * d, 2.5f * d, w - 1 * d, h - 1 * d)
        c.drawRoundRect(body, 2.5f * d, 2.5f * d, p)
        val frac = (level.coerceIn(0, 100) / 100f).coerceAtLeast(0.08f)
        val inner = RectF(body.left + 2.2f * d, body.top + 2.2f * d, body.right - 2.2f * d, body.bottom - 2.2f * d)
        c.drawRect(inner.left, inner.bottom - inner.height() * frac, inner.right, inner.bottom, f)
    }
}
