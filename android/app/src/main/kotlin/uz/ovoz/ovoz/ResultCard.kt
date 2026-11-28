package uz.ovoz.ovoz

import android.annotation.SuppressLint
import android.content.Context
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.text.TextUtils
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/** Small card that pops out next to the bubble with the transcription (or an error). */
@SuppressLint("ViewConstructor", "SetTextI18n")
class ResultCard(
    ctx: Context,
    text: String,
    isError: Boolean,
    subtitle: String,
    copied: Boolean,
    private val onCopy: () -> Unit,
    private val onRetry: (() -> Unit)?,
    private val onClose: () -> Unit,
    private val onOpenApp: () -> Unit,
    val onInteract: () -> Unit,
) : FrameLayout(ctx) {
    private val dp = ctx.resources.displayMetrics.density
    private val dark = (ctx.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES
    private val fg = if (dark) 0xFFF1F1F6.toInt() else 0xFF1B1B2F.toInt()
    private val muted = if (dark) 0xFFA0A0B8.toInt() else 0xFF6B6B80.toInt()
    private val accent = 0xFF5B5BF7.toInt()
    private lateinit var copyBtn: TextView

    init {
        val pad = (12 * dp).toInt()
        setPadding(pad, pad, pad, pad) // room for the shadow
        clipToPadding = false
        val card = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable().apply {
                cornerRadius = 22 * dp
                setColor(if (dark) 0xFF23233A.toInt() else Color.WHITE)
                setStroke((1 * dp).toInt(), if (dark) 0x22FFFFFF else 0x14000000)
            }
            elevation = 10 * dp
            setPadding((16 * dp).toInt(), (12 * dp).toInt(), (10 * dp).toInt(), (12 * dp).toInt())
        }

        // header
        val header = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        val dot = View(ctx).apply {
            background = GradientDrawable().apply { shape = GradientDrawable.OVAL; setColor(if (isError) 0xFFFA5252.toInt() else 0xFF12B886.toInt()) }
        }
        header.addView(dot, LinearLayout.LayoutParams((8 * dp).toInt(), (8 * dp).toInt()).apply { rightMargin = (8 * dp).toInt() })
        val title = TextView(ctx).apply {
            this.text = if (isError) "Xatolik" else "Matn tayyor"
            setTextColor(fg); textSize = 14f; typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        header.addView(title)
        val sub = TextView(ctx).apply {
            this.text = "  ·  $subtitle"; setTextColor(muted); textSize = 12f
            maxLines = 1; ellipsize = TextUtils.TruncateAt.END
        }
        header.addView(sub, LinearLayout.LayoutParams(0, -2, 1f))
        val close = TextView(ctx).apply {
            this.text = "✕"; setTextColor(muted); textSize = 16f; gravity = Gravity.CENTER
            setOnClickListener { onClose() }
        }
        header.addView(close, LinearLayout.LayoutParams((34 * dp).toInt(), (30 * dp).toInt()))
        card.addView(header)

        // body
        val scroll = object : ScrollView(ctx) {
            override fun onMeasure(w: Int, h: Int) {
                super.onMeasure(w, MeasureSpec.makeMeasureSpec((200 * dp).toInt(), MeasureSpec.AT_MOST))
            }
        }
        val body = TextView(ctx).apply {
            this.text = text
            setTextColor(if (isError) 0xFFE03131.toInt() else fg)
            textSize = 16f
            setLineSpacing(3 * dp, 1f)
        }
        scroll.addView(body)
        card.addView(scroll, LinearLayout.LayoutParams(-1, -2).apply { topMargin = (8 * dp).toInt(); rightMargin = (6 * dp).toInt() })

        // actions
        val actions = LinearLayout(ctx).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.END or Gravity.CENTER_VERTICAL }
        val secondary = pill(if (onRetry != null) "Qayta urinish" else "Tarix", filled = false) {
            if (onRetry != null) onRetry.invoke() else onOpenApp()
        }
        actions.addView(secondary)
        if (!isError) {
            copyBtn = pill(if (copied) "✓ Nusxalandi" else "Nusxalash", filled = true) {
                onCopy(); markCopied()
            }
            if (copied) copyBtn.alpha = 0.85f
            actions.addView(copyBtn, LinearLayout.LayoutParams(-2, -2).apply { leftMargin = (8 * dp).toInt() })
        }
        card.addView(actions, LinearLayout.LayoutParams(-1, -2).apply { topMargin = (12 * dp).toInt(); rightMargin = (4 * dp).toInt() })

        addView(card, LayoutParams(-1, -2))
    }

    fun markCopied() {
        if (::copyBtn.isInitialized) { copyBtn.text = "✓ Nusxalandi"; copyBtn.alpha = 0.85f }
    }

    private fun pill(label: String, filled: Boolean, click: () -> Unit) = TextView(context).apply {
        text = label
        textSize = 14f
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        gravity = Gravity.CENTER
        setPadding((16 * dp).toInt(), (9 * dp).toInt(), (16 * dp).toInt(), (9 * dp).toInt())
        background = GradientDrawable().apply {
            cornerRadius = 50 * dp
            if (filled) {
                colors = intArrayOf(0xFF5B5BF7.toInt(), 0xFF9B5CFF.toInt())
                orientation = GradientDrawable.Orientation.LEFT_RIGHT
            } else {
                setColor(if (dark) 0x22FFFFFF else 0x115B5BF7)
            }
        }
        setTextColor(if (filled) Color.WHITE else if (dark) 0xFFC8C8FF.toInt() else accent)
        setOnClickListener { click() }
    }

    override fun dispatchTouchEvent(ev: MotionEvent): Boolean {
        if (ev.action == MotionEvent.ACTION_OUTSIDE) { onClose(); return true }
        onInteract()
        return super.dispatchTouchEvent(ev)
    }
}
