package uz.ovoz.ovoz

import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.*
import android.view.View
import android.view.animation.LinearInterpolator
import kotlin.math.PI
import kotlin.math.min
import kotlin.math.sin

enum class BubbleState { IDLE, RECORDING, LOADING, SUCCESS, ERROR }

/** The floating mic button itself. Pure Canvas drawing, animated per state. */
@SuppressLint("ViewConstructor")
class BubbleView(ctx: Context, var sizePx: Int, val padPx: Int) : View(ctx) {
    var state = BubbleState.IDLE
        set(v) { field = v; stateChangedAt = System.currentTimeMillis(); invalidate() }
    var level = 0f
    var tapMode = false
    var held = false
        set(v) { field = v; invalidate() }

    private var stateChangedAt = System.currentTimeMillis()
    private var smooth = 0f
    private var pressScale = 1f
    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val shadow = Paint(Paint.ANTI_ALIAS_FLAG)
    private val glyph = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE; style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND
    }
    private val glyphFill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
    private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND }
    private val rim = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = 0x55FFFFFF }

    private val ticker = ValueAnimator.ofFloat(0f, 1f).apply {
        duration = 1000; repeatCount = ValueAnimator.INFINITE; interpolator = LinearInterpolator()
        addUpdateListener { if (needsFrame()) invalidate() }
    }

    init { setLayerType(LAYER_TYPE_SOFTWARE, null) } // needed for blurred shadow

    override fun onAttachedToWindow() { super.onAttachedToWindow(); ticker.start() }
    override fun onDetachedFromWindow() { ticker.cancel(); super.onDetachedFromWindow() }

    override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
        super.onLayout(changed, l, t, r, b)
        // The bubble sits on the screen edge: keep the system back-gesture from stealing its touches.
        if (android.os.Build.VERSION.SDK_INT >= 29) systemGestureExclusionRects = listOf(Rect(0, 0, r - l, b - t))
    }

    private fun colors(): IntArray = when (state) {
        BubbleState.RECORDING -> intArrayOf(0xFFFF4D6D.toInt(), 0xFFFF7A59.toInt())
        BubbleState.SUCCESS -> intArrayOf(0xFF12B886.toInt(), 0xFF38D9A9.toInt())
        BubbleState.ERROR -> intArrayOf(0xFFF76707.toInt(), 0xFFFA5252.toInt())
        else -> intArrayOf(0xFF5B5BF7.toInt(), 0xFF9B5CFF.toInt())
    }

    override fun onDraw(c: Canvas) {
        val t = System.currentTimeMillis()
        smooth += (level - smooth) * 0.35f
        pressScale += ((if (held) 0.9f else 1f) - pressScale) * 0.3f
        val cx = width / 2f
        val cy = height / 2f
        var r = sizePx / 2f * pressScale
        if (state == BubbleState.RECORDING) r *= 1f + smooth * 0.08f
        if (state == BubbleState.SUCCESS) {
            val p = ((t - stateChangedAt) / 300f).coerceIn(0f, 1f)
            r *= 1f + 0.12f * sin(p * PI).toFloat()
        }

        // soft shadow
        val col = colors()
        shadow.color = Color.TRANSPARENT
        shadow.setShadowLayer(padPx * 0.8f, 0f, padPx * 0.25f, (col[0] and 0x00FFFFFF) or 0x66000000)
        c.drawCircle(cx, cy, r, shadow)

        fill.shader = LinearGradient(cx - r, cy - r, cx + r, cy + r, col[0], col[1], Shader.TileMode.CLAMP)
        c.drawCircle(cx, cy, r, fill)
        // glossy highlight
        fill.shader = RadialGradient(cx - r * 0.35f, cy - r * 0.45f, r * 1.1f, 0x40FFFFFF, 0x00FFFFFF, Shader.TileMode.CLAMP)
        c.drawCircle(cx, cy, r, fill)
        rim.strokeWidth = r * 0.04f
        c.drawCircle(cx, cy, r - rim.strokeWidth, rim)

        when (state) {
            BubbleState.IDLE -> drawMic(c, cx, cy, r)
            BubbleState.RECORDING -> if (tapMode) drawStop(c, cx, cy, r) else drawBars(c, cx, cy, r, t)
            BubbleState.LOADING -> drawLoading(c, cx, cy, r, t)
            BubbleState.SUCCESS -> drawCheck(c, cx, cy, r, t)
            BubbleState.ERROR -> drawBang(c, cx, cy, r)
        }
    }

    private fun drawMic(c: Canvas, cx: Float, cy: Float, r: Float) {
        val w = r * 0.42f
        val h = r * 0.72f
        val top = cy - r * 0.52f
        glyphFill.color = Color.WHITE
        c.drawRoundRect(RectF(cx - w / 2, top, cx + w / 2, top + h), w / 2, w / 2, glyphFill)
        glyph.strokeWidth = r * 0.1f
        val arcR = r * 0.38f
        val arcCy = top + h - w / 2 - r * 0.02f
        c.drawArc(RectF(cx - arcR, arcCy - arcR, cx + arcR, arcCy + arcR), 10f, 160f, false, glyph)
        c.drawLine(cx, arcCy + arcR, cx, cy + r * 0.55f, glyph)
        c.drawLine(cx - r * 0.2f, cy + r * 0.55f, cx + r * 0.2f, cy + r * 0.55f, glyph)
    }

    private fun drawBars(c: Canvas, cx: Float, cy: Float, r: Float, t: Long) {
        glyph.strokeWidth = r * 0.13f
        val n = 5
        val gap = r * 0.22f
        for (i in 0 until n) {
            val x = cx + (i - (n - 1) / 2f) * gap
            val wave = (sin(t / 130.0 + i * 1.3) * 0.5 + 0.5).toFloat()
            val shape = floatArrayOf(0.45f, 0.75f, 1f, 0.75f, 0.45f)[i]
            val h = r * (0.14f + shape * (0.18f + smooth * 0.55f) * (0.55f + 0.45f * wave))
            c.drawLine(x, cy - h, x, cy + h, glyph)
        }
    }

    private fun drawStop(c: Canvas, cx: Float, cy: Float, r: Float) {
        val s = r * 0.34f
        glyphFill.color = Color.WHITE
        c.drawRoundRect(RectF(cx - s, cy - s, cx + s, cy + s), s * 0.3f, s * 0.3f, glyphFill)
    }

    private fun drawLoading(c: Canvas, cx: Float, cy: Float, r: Float, t: Long) {
        ring.strokeWidth = r * 0.09f
        val rr = r * 0.78f
        val rect = RectF(cx - rr, cy - rr, cx + rr, cy + rr)
        ring.color = 0x40FFFFFF
        c.drawCircle(cx, cy, rr, ring)
        ring.color = Color.WHITE
        val start = (t % 900) / 900f * 360f
        val sweep = 70f + 60f * sin(t / 300.0).toFloat()
        c.drawArc(rect, start, sweep, false, ring)
        for (i in 0 until 3) {
            val ph = sin(t / 160.0 - i * 0.9).toFloat()
            glyphFill.color = Color.argb((170 + 85 * ph).toInt().coerceIn(0, 255), 255, 255, 255)
            c.drawCircle(cx + (i - 1) * r * 0.26f, cy - ph * r * 0.06f, r * 0.075f, glyphFill)
        }
    }

    private fun drawCheck(c: Canvas, cx: Float, cy: Float, r: Float, t: Long) {
        val p = ((t - stateChangedAt) / 350f).coerceIn(0f, 1f)
        glyph.strokeWidth = r * 0.14f
        val a = PointF(cx - r * 0.36f, cy + r * 0.02f)
        val b = PointF(cx - r * 0.1f, cy + r * 0.28f)
        val d = PointF(cx + r * 0.4f, cy - r * 0.26f)
        val path = Path()
        path.moveTo(a.x, a.y)
        if (p < 0.4f) {
            val q = p / 0.4f
            path.lineTo(a.x + (b.x - a.x) * q, a.y + (b.y - a.y) * q)
        } else {
            path.lineTo(b.x, b.y)
            val q = (p - 0.4f) / 0.6f
            path.lineTo(b.x + (d.x - b.x) * q, b.y + (d.y - b.y) * q)
        }
        c.drawPath(path, glyph)
    }

    private fun drawBang(c: Canvas, cx: Float, cy: Float, r: Float) {
        glyph.strokeWidth = r * 0.15f
        c.drawLine(cx, cy - r * 0.38f, cx, cy + r * 0.1f, glyph)
        glyphFill.color = Color.WHITE
        c.drawCircle(cx, cy + r * 0.36f, r * 0.09f, glyphFill)
    }

    private fun needsFrame(): Boolean =
        state != BubbleState.IDLE || kotlin.math.abs(pressScale - (if (held) 0.9f else 1f)) > 0.002f

    fun windowSize() = sizePx + padPx * 2
    @Suppress("unused") fun minSide() = min(width, height)
}
