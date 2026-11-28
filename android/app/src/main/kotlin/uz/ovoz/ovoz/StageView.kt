package uz.ovoz.ovoz

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.*
import android.view.View
import android.view.animation.LinearInterpolator
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

enum class StageMode { NONE, DRAG, RECORD }

/**
 * Full-screen, non-touchable layer under the bubble: the voice-reactive aura while recording
 * and the "drop here to close" target while dragging.
 */
class StageView(ctx: Context) : View(ctx) {
    var mode = StageMode.NONE
        set(v) {
            if (field != v) { field = v; modeAt = System.currentTimeMillis() }
            if (v == StageMode.NONE) fadeOutFrom = System.currentTimeMillis()
            invalidate()
            postInvalidateDelayed(260)
        }
    /** Bubble centre and radius in screen coordinates. */
    var bx = 0f; var by = 0f; var br = 0f
    var level = 0f
    var hoverClose = false
    var recordStart = 0L
    var tapMode = false
    var closeCx = 0f; var closeCy = 0f
    private var modeAt = 0L
    private var fadeOutFrom = 0L
    private var lastMode = StageMode.NONE
    private var smooth = 0f
    private var hoverAnim = 0f
    private val dp = ctx.resources.displayMetrics.density
    private val screenOffset = IntArray(2)

    private val p = Paint(Paint.ANTI_ALIAS_FLAG)
    private val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND }
    private val text = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE; textAlign = Paint.Align.CENTER
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
    }

    private val ticker = ValueAnimator.ofFloat(0f, 1f).apply {
        duration = 1000; repeatCount = ValueAnimator.INFINITE; interpolator = LinearInterpolator()
        addUpdateListener { if (mode != StageMode.NONE || System.currentTimeMillis() - fadeOutFrom < 300) invalidate() }
    }

    override fun onAttachedToWindow() { super.onAttachedToWindow(); ticker.start() }
    override fun onDetachedFromWindow() { ticker.cancel(); super.onDetachedFromWindow() }

    override fun onDraw(c: Canvas) {
        val now = System.currentTimeMillis()
        if (mode != StageMode.NONE) lastMode = mode
        val appear = if (mode != StageMode.NONE) ((now - modeAt) / 220f).coerceIn(0f, 1f)
        else (1f - (now - fadeOutFrom) / 220f).coerceIn(0f, 1f)
        if (appear <= 0f) return
        // keep animating while visible or fading out (self-scheduling, independent of the ticker)
        postInvalidateOnAnimation()
        getLocationOnScreen(screenOffset)
        c.save()
        c.translate(-screenOffset[0].toFloat(), -screenOffset[1].toFloat())
        when (lastMode) {
            StageMode.RECORD -> drawRecord(c, now, appear)
            StageMode.DRAG -> drawDrag(c, appear)
            else -> {}
        }
        c.restore()
    }

    private fun drawRecord(c: Canvas, now: Long, appear: Float) {
        smooth += (level - smooth) * 0.25f
        val r0 = br
        val t = (now - modeAt) / 1000f
        // aura glow
        val glowR = r0 * (2.3f + smooth * 1.2f)
        p.shader = RadialGradient(bx, by, glowR,
            intArrayOf(0x00FF4D6D, a(0x77, appear, 0xFF4D6D), a(0x33, appear, 0x9B5CFF), 0x009B5CFF),
            floatArrayOf(0f, r0 / glowR, 0.7f, 1f), Shader.TileMode.CLAMP)
        c.drawCircle(bx, by, glowR, p)
        p.shader = null

        // expanding ripples
        for (i in 0 until 3) {
            val ph = ((t / 1.6f) + i / 3f) % 1f
            val rr = r0 + ph * r0 * (1.4f + smooth * 0.8f)
            stroke.strokeWidth = 2.2f * dp
            stroke.color = a(((1f - ph) * 150).toInt(), appear, 0xFFFFFF)
            c.drawCircle(bx, by, rr, stroke)
        }

        // voice-reactive organic blob ring
        val path = Path()
        val steps = 90
        for (s in 0..steps) {
            val th = s / steps.toFloat() * 2 * PI
            val wob = sin(5 * th + t * 3.1) * 0.55 + sin(3 * th - t * 2.3) * 0.45
            val rr = r0 + 7 * dp + (4 + smooth * 18) * dp * (0.5f + 0.5f * wob.toFloat())
            val x = bx + (rr * cos(th)).toFloat()
            val y = by + (rr * sin(th)).toFloat()
            if (s == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        path.close()
        stroke.strokeWidth = 3f * dp
        stroke.shader = SweepGradient(bx, by, intArrayOf(
            a(0xFF, appear, 0xFF4D6D), a(0xFF, appear, 0xFFB86B), a(0xFF, appear, 0x9B5CFF), a(0xFF, appear, 0xFF4D6D)), null)
        c.save(); c.rotate(t * 60f, bx, by); c.drawPath(path, stroke); c.restore()
        stroke.shader = null

        // timer pill, placed toward the screen centre
        val secs = ((System.currentTimeMillis() - recordStart) / 1000).toInt()
        val label = String.format("%d:%02d", secs / 60, secs % 60)
        val hint = if (tapMode) "Tugatish uchun bosing" else "Qo‘yib yuboring"
        text.textSize = 15 * dp
        val w1 = text.measureText(label)
        val hintPaint = Paint(text).apply { textSize = 12 * dp; typeface = Typeface.DEFAULT; color = a(0xDD, appear, 0xFFFFFF) }
        val w = maxOf(w1 + 26 * dp, hintPaint.measureText(hint)) + 28 * dp
        val h = 52 * dp
        val onRight = bx > width / 2f
        val gap = r0 * 2.4f + smooth * r0
        var left = if (onRight) bx - gap - w else bx + gap
        left = left.coerceIn(8 * dp, width - w - 8 * dp)
        var top = by - h / 2
        top = top.coerceIn(30 * dp, height - h - 30 * dp)
        p.color = a(0xE6, appear, 0x1B1B2F)
        c.drawRoundRect(RectF(left, top, left + w, top + h), h / 2, h / 2, p)
        val dotA = (0.5f + 0.5f * sin(t * 6.0).toFloat())
        p.color = a((120 + 135 * dotA).toInt(), appear, 0xFF4D6D)
        val cx = left + w / 2
        c.drawCircle(cx - w1 / 2 - 10 * dp, top + 20 * dp, 4.5f * dp, p)
        c.drawText(label, cx + 4 * dp, top + 25 * dp, text)
        c.drawText(hint, cx, top + 42 * dp, hintPaint)
    }

    private fun drawDrag(c: Canvas, appear: Float) {
        hoverAnim += ((if (hoverClose) 1f else 0f) - hoverAnim) * 0.25f
        // bottom gradient
        val gh = 260 * dp
        p.shader = LinearGradient(0f, height - gh, 0f, height.toFloat(),
            0x00000000, a(0x99, appear, 0x000000), Shader.TileMode.CLAMP)
        c.drawRect(0f, height - gh, width.toFloat(), height.toFloat() + screenOffset[1], p)
        p.shader = null
        val r = (30 + 10 * hoverAnim) * dp * (0.6f + 0.4f * appear)
        p.color = a((0x55 + 0x77 * hoverAnim).toInt(), appear, if (hoverClose) 0xFF4D6D else 0xFFFFFF)
        c.drawCircle(closeCx, closeCy, r, p)
        stroke.color = a(0xFF, appear, 0xFFFFFF)
        stroke.strokeWidth = 2f * dp
        c.drawCircle(closeCx, closeCy, r, stroke)
        val s = 9 * dp
        stroke.strokeWidth = 3f * dp
        c.drawLine(closeCx - s, closeCy - s, closeCx + s, closeCy + s, stroke)
        c.drawLine(closeCx + s, closeCy - s, closeCx - s, closeCy + s, stroke)
        text.textSize = 13 * dp
        text.color = a(0xEE, appear, 0xFFFFFF)
        c.drawText(if (hoverClose) "Qo‘yib yuboring — yopiladi" else "Yopish uchun shu yerga olib keling", closeCx, closeCy - r - 14 * dp, text)
        text.color = Color.WHITE
    }

    private fun a(alpha: Int, appear: Float, rgb: Int): Int =
        ((alpha.coerceIn(0, 255) * appear).toInt() shl 24) or (rgb and 0xFFFFFF)
}
