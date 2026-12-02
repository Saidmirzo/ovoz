package uz.ovoz.ovoz

import android.Manifest
import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.graphics.PixelFormat
import android.graphics.Point
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.view.Gravity
import android.view.MotionEvent
import android.view.ViewConfiguration
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.view.animation.OvershootInterpolator
import android.widget.Toast
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.hypot

/**
 * Foreground service (type = microphone) that owns the floating bubble, the animation stage
 * and the result card. Lives on after the activity is closed.
 */
class BubbleService : Service() {
    companion object {
        @Volatile var running = false
        var instance: BubbleService? = null
        /** Set by MainActivity so Flutter can refresh history / switch state. */
        var listener: ((event: String) -> Unit)? = null
        const val ACTION_STOP = "uz.ovoz.action.STOP"
        private const val CHANNEL = "ovoz_bubble"
        private const val NOTIF_ID = 7
        /** Peak level below this (~ -46 dBFS) means nobody spoke. */
        const val SILENCE_LEVEL = 0.2f
    }

    private lateinit var wm: WindowManager
    private lateinit var bubble: BubbleView
    private lateinit var bp: WindowManager.LayoutParams
    private lateinit var stage: StageView
    private lateinit var sp: WindowManager.LayoutParams
    private var card: ResultCard? = null
    private var cardClosedAt = 0L
    private val main = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()
    private var settings = OvozSettings()
    private var recorder: VoiceRecorder? = null
    private var recFile: File? = null
    private var tapMode = false
    private var busy = false
    private var onRight = true
    private var tucked = false
    private var posAnim: ValueAnimator? = null
    private var hoverClose = false
    private var closing = false

    private val dp get() = resources.displayMetrics.density
    private fun px(v: Float) = (v * dp).toInt()

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        settings = OvozSettings.load(this)
        if (!goForeground()) { stopSelf(); return }
        running = true
        instance = this
        wm = getSystemService(WINDOW_SERVICE) as WindowManager
        setupWindows()
        listener?.invoke("bubble")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) closeBubble(animated = false)
        // Debug builds only: feed a WAV file through the bubble pipeline (emulators have no real mic).
        val debuggable = (applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (debuggable && intent?.action == "uz.ovoz.action.TEST_FILE") {
            val src = File(intent.getStringExtra("path") ?: "")
            if (src.exists() && !busy && recorder == null && ::bubble.isInitialized) {
                val dir = File(filesDir, "audio").apply { mkdirs() }
                val f = SpeechEncoder.encodeWav(src, File(dir, "test_${System.currentTimeMillis()}"),
                    intent.getStringExtra("ext") ?: SpeechEncoder.preferredExt())
                android.util.Log.i("Ovoz", "test file encoded: ${f.name} ${src.length()} -> ${f.length()} bytes")
                if (tucked) tuck(false)
                transcribe(f, 3700, null)
            }
        }
        return START_NOT_STICKY
    }

    private fun goForeground(): Boolean {
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(NotificationChannel(CHANNEL, "Suzuvchi tugma", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Ovoz yordamchisi fonda ishlayotganini bildiradi"
                setShowBadge(false)
            })
        }
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE)
        val stop = PendingIntent.getService(this, 1, Intent(this, BubbleService::class.java).setAction(ACTION_STOP), PendingIntent.FLAG_IMMUTABLE)
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else @Suppress("DEPRECATION") Notification.Builder(this)
        val n = b.setSmallIcon(R.drawable.ic_stat_mic)
            .setContentTitle("Ovoz faol")
            .setContentText("Tugmani bosib turing va gapiring")
            .setContentIntent(open)
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, "Yopish", stop).build())
            .build()
        return try {
            if (Build.VERSION.SDK_INT >= 29) startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
            else startForeground(NOTIF_ID, n)
            true
        } catch (e: Exception) {
            false
        }
    }

    // ---------------------------------------------------------------- windows

    private fun overlayType() =
        if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE

    private fun screen(): Point {
        return if (Build.VERSION.SDK_INT >= 30) {
            val b = wm.currentWindowMetrics.bounds
            Point(b.width(), b.height())
        } else {
            val p = Point()
            @Suppress("DEPRECATION") wm.defaultDisplay.getRealSize(p)
            p
        }
    }

    private fun setupWindows() {
        // Stage first so it sits below the bubble.
        stage = StageView(this)
        sp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            // Untrusted-touch rule (Android 12+): pass-through overlays must be <= 0.8 opacity.
            if (Build.VERSION.SDK_INT >= 31) alpha = 0.8f
            if (Build.VERSION.SDK_INT >= 28) layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        wm.addView(stage, sp)

        bubble = BubbleView(this, px(settings.bubbleSize.toFloat()), px(12f))
        val w = bubble.windowSize()
        val prefs = getSharedPreferences("ovoz_bubble", MODE_PRIVATE)
        onRight = prefs.getBoolean("right", true)
        val scr = screen()
        bp = WindowManager.LayoutParams(
            w, w, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = dockX(onRight, false)
            y = (scr.y * prefs.getFloat("yFrac", 0.38f)).toInt()
            if (Build.VERSION.SDK_INT >= 28) layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        bubble.setOnTouchListener(touch)
        bubble.scaleX = 0f; bubble.scaleY = 0f
        wm.addView(bubble, bp)
        bubble.animate().scaleX(1f).scaleY(1f).setDuration(380).setInterpolator(OvershootInterpolator(2f)).start()
        scheduleTuck(2500)
    }

    private fun dockX(right: Boolean, tuck: Boolean): Int {
        val scr = screen()
        val w = bubble.windowSize()
        val hide = if (tuck) (bubble.sizePx * 0.45f).toInt() + bubble.padPx else 0
        return if (right) scr.x - w + hide else -hide
    }

    private fun clampY(y: Int): Int {
        val scr = screen()
        return y.coerceIn(px(28f), scr.y - bubble.windowSize() - px(56f))
    }

    private fun moveTo(x: Int, y: Int, duration: Long = 320, overshoot: Boolean = true, end: (() -> Unit)? = null) {
        posAnim?.cancel()
        val sx = bp.x; val sy = bp.y
        posAnim = ValueAnimator.ofFloat(0f, 1f).apply {
            this.duration = duration
            interpolator = if (overshoot) OvershootInterpolator(1.1f) else DecelerateInterpolator()
            addUpdateListener {
                val f = it.animatedValue as Float
                bp.x = (sx + (x - sx) * f).toInt()
                bp.y = (sy + (y - sy) * f).toInt()
                safeUpdate()
            }
            addListener(object : android.animation.AnimatorListenerAdapter() {
                override fun onAnimationEnd(animation: android.animation.Animator) { end?.invoke() }
            })
            start()
        }
    }

    private fun safeUpdate() {
        if (closing || !bubble.isAttachedToWindow) return
        try { wm.updateViewLayout(bubble, bp) } catch (_: Exception) {}
        syncStage()
    }

    private fun syncStage() {
        val w = bubble.windowSize()
        stage.bx = bp.x + w / 2f
        stage.by = bp.y + w / 2f
        stage.br = bubble.sizePx / 2f
    }

    private fun tuck(t: Boolean) {
        tucked = t
        bubble.animate().alpha(if (t) settings.idleOpacity.toFloat() else 1f).setDuration(250).start()
        moveTo(dockX(onRight, t), bp.y, if (t) 380 else 260, overshoot = !t)
    }

    private val tuckRunnable = Runnable {
        if (bubble.state == BubbleState.IDLE && card == null && recorder == null && !busy) tuck(true)
    }

    private fun scheduleTuck(delay: Long = 3000) {
        main.removeCallbacks(tuckRunnable)
        main.postDelayed(tuckRunnable, delay)
    }

    // ---------------------------------------------------------------- gestures


    private val touch by lazy { object : android.view.View.OnTouchListener {
        var downX = 0f; var downY = 0f; var startX = 0; var startY = 0
        var dragging = false; var longFired = false
        val slop by lazy { ViewConfiguration.get(this@BubbleService).scaledTouchSlop * 1.4f }
        val longPress = Runnable {
            if (!dragging && !busy && recorder == null) { longFired = true; startRecording(tap = false) }
        }

        override fun onTouch(v: android.view.View, ev: MotionEvent): Boolean {
            when (ev.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    main.removeCallbacks(tuckRunnable)
                    posAnim?.cancel()
                    downX = ev.rawX; downY = ev.rawY; startX = bp.x; startY = bp.y
                    dragging = false; longFired = false
                    bubble.held = true
                    if (recorder == null) main.postDelayed(longPress, 280)
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = ev.rawX - downX; val dy = ev.rawY - downY
                    if (!dragging && !longFired && recorder == null && hypot(dx, dy) > slop) {
                        dragging = true
                        main.removeCallbacks(longPress)
                        bubble.held = false
                        beginDrag()
                    }
                    if (dragging) dragTo(startX + dx.toInt(), startY + dy.toInt())
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    main.removeCallbacks(longPress)
                    bubble.held = false
                    when {
                        dragging -> endDrag()
                        longFired -> if (recorder != null && !tapMode) stopRecording()
                        ev.actionMasked == MotionEvent.ACTION_UP -> onTap()
                    }
                }
            }
            return true
        }
    } }

    private fun onTap() {
        when {
            recorder != null && tapMode -> stopRecording()
            busy -> {}
            card != null -> hideCard()
            System.currentTimeMillis() - cardClosedAt < 350 -> scheduleTuck()
            tucked -> { tuck(false); haptic(light = true); scheduleTuck(3500) }
            else -> startRecording(tap = true)
        }
    }

    private fun beginDrag() {
        hideCard()
        tucked = false
        bubble.animate().alpha(1f).setDuration(150).start()
        val scr = screen()
        stage.closeCx = scr.x / 2f
        stage.closeCy = scr.y - px(130f).toFloat()
        stage.hoverClose = false
        hoverClose = false
        stage.mode = StageMode.DRAG
    }

    private fun dragTo(nx: Int, ny: Int) {
        val w = bubble.windowSize()
        val cx = nx + w / 2f; val cy = ny + w / 2f
        val near = hypot(cx - stage.closeCx, cy - stage.closeCy) < px(85f)
        if (near != hoverClose) { hoverClose = near; stage.hoverClose = near; if (near) haptic(light = true) }
        if (near) {
            bp.x = (stage.closeCx - w / 2f).toInt(); bp.y = (stage.closeCy - w / 2f).toInt()
        } else {
            bp.x = nx; bp.y = ny
        }
        safeUpdate()
    }

    private fun endDrag() {
        stage.mode = StageMode.NONE
        if (hoverClose) { closeBubble(animated = true); return }
        val scr = screen()
        onRight = bp.x + bubble.windowSize() / 2 > scr.x / 2
        val y = clampY(bp.y)
        getSharedPreferences("ovoz_bubble", MODE_PRIVATE).edit()
            .putBoolean("right", onRight).putFloat("yFrac", y / scr.y.toFloat()).apply()
        moveTo(dockX(onRight, false), y, 420)
        scheduleTuck()
    }

    // ---------------------------------------------------------------- recording

    private fun startRecording(tap: Boolean) {
        settings = OvozSettings.load(this)
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            showCard("Mikrofon ruxsati berilmagan. Ilovani ochib ruxsat bering.", isError = true, subtitle = "Ruxsat", copied = false, retry = null)
            return
        }
        hideCard()
        val dir = File(filesDir, "audio").apply { mkdirs() }
        val r = VoiceRecorder(File(dir, "rec_${System.currentTimeMillis()}")) { lvl -> bubble.level = lvl; stage.level = lvl }
        try {
            r.start()
        } catch (e: Exception) {
            showCard("Mikrofonni ochib bo‘lmadi: ${e.message}", isError = true, subtitle = "Mikrofon", copied = false, retry = null)
            return
        }
        recorder = r; recFile = r.file; tapMode = tap
        haptic()
        if (tucked) tuck(false)
        bubble.tapMode = tap
        bubble.state = BubbleState.RECORDING
        syncStage()
        stage.tapMode = tap
        stage.recordStart = System.currentTimeMillis()
        stage.mode = StageMode.RECORD
        main.postDelayed(maxDuration, 5 * 60 * 1000L)
    }

    private val maxDuration = Runnable { if (recorder != null) stopRecording() }

    private fun stopRecording() {
        main.removeCallbacks(maxDuration)
        val r = recorder ?: return
        val f = recFile ?: return
        recorder = null
        val dur = r.stop()
        bubble.level = 0f
        stage.mode = StageMode.NONE
        if (dur < 700) {
            f.delete()
            bubble.state = BubbleState.IDLE
            Toast.makeText(this, "Juda qisqa — bosib turib gapiring", Toast.LENGTH_SHORT).show()
            scheduleTuck()
            return
        }
        if (r.peakLevel < SILENCE_LEVEL) {
            f.delete()
            bubble.state = BubbleState.ERROR
            haptic()
            showCard("Ovoz eshitilmadi. Mikrofonga yaqinroq va balandroq gapirib ko‘ring.", true, "Jimlik", false, null)
            main.postDelayed({ if (bubble.state == BubbleState.ERROR) bubble.state = BubbleState.IDLE }, 1800)
            return
        }
        haptic(light = true)
        transcribe(f, dur, null)
    }

    private fun transcribe(file: File, durationMs: Long, existingId: Long?) {
        busy = true
        hideCard()
        bubble.state = BubbleState.LOADING
        val s = OvozSettings.load(this).also { settings = it }
        io.execute {
            val t0 = System.currentTimeMillis()
            val db = HistoryDb(this)
            try {
                val res = Gemini.transcribe(file, s)
                val latency = System.currentTimeMillis() - t0
                var path: String? = file.absolutePath
                if (!s.saveAudio) { file.delete(); path = null }
                if (existingId != null) db.update(existingId, res.text, res.model, "ok", null, latency)
                else db.insert(res.text, durationMs, res.model, path, "ok", null, latency)
                main.post { onResult(res, latency) }
            } catch (e: Exception) {
                val msg = if (e is TranscribeException) e.message ?: "Xatolik" else "Xatolik: ${e.message}"
                val latency = System.currentTimeMillis() - t0
                val id = if (existingId != null) { db.update(existingId, "", null, "error", msg, latency); existingId }
                else db.insert("", durationMs, null, file.absolutePath, "error", msg, latency)
                main.post { onFailure(msg, file, durationMs, id) }
            } finally {
                db.close()
            }
        }
    }

    private fun onResult(res: TranscribeResult, latency: Long) {
        busy = false
        if (closing) return
        bubble.state = BubbleState.SUCCESS
        haptic(light = true)
        if (settings.autoCopy) copy(res.text)
        val sub = "${prettyModel(res.model)} · ${"%.1f".format(latency / 1000f)} s"
        if (settings.showResult) showCard(res.text, false, sub, settings.autoCopy, null)
        else if (settings.autoCopy) Toast.makeText(this, "✓ Matn nusxalandi", Toast.LENGTH_SHORT).show()
        main.postDelayed({ if (bubble.state == BubbleState.SUCCESS) bubble.state = BubbleState.IDLE }, 1600)
        if (card == null) scheduleTuck()
        listener?.invoke("history")
    }

    private fun onFailure(msg: String, file: File, durationMs: Long, id: Long) {
        busy = false
        if (closing) return
        bubble.state = BubbleState.ERROR
        haptic()
        showCard(msg, true, "Matnga aylantirilmadi", false) { transcribe(file, durationMs, id) }
        main.postDelayed({ if (bubble.state == BubbleState.ERROR) bubble.state = BubbleState.IDLE }, 2200)
        listener?.invoke("history")
    }

    private fun prettyModel(m: String) = m.removePrefix("gemini-").replace("-", " ").replaceFirstChar { it.uppercase() }

    private fun copy(text: String) {
        val cm = getSystemService(CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText("Ovoz", text))
    }

    // ---------------------------------------------------------------- result card

    private val hideCardRunnable = Runnable { hideCard() }

    private fun showCard(text: String, isError: Boolean, subtitle: String, copied: Boolean, retry: (() -> Unit)?) {
        hideCard(animated = false)
        val scr = screen()
        val w = minOf(scr.x - px(8f), px(380f))
        val c = ResultCard(this, text, isError, subtitle, copied,
            onCopy = { copy(text) },
            onRetry = retry?.let { r -> { hideCard(); r() } },
            onClose = { hideCard() },
            onOpenApp = { hideCard(); openApp("history") },
            onInteract = { restartCardTimer() },
        )
        val bubbleCy = bp.y + bubble.windowSize() / 2
        val below = bubbleCy < scr.y * 0.45f
        val lp = WindowManager.LayoutParams(
            w, WindowManager.LayoutParams.WRAP_CONTENT, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            x = (scr.x - w) / 2
            if (below) { gravity = Gravity.TOP or Gravity.START; y = bp.y + bubble.windowSize() - px(10f) }
            else { gravity = Gravity.BOTTOM or Gravity.START; y = scr.y - bp.y - px(10f) }
            if (Build.VERSION.SDK_INT >= 28) layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        c.alpha = 0f; c.scaleX = 0.85f; c.scaleY = 0.85f
        c.pivotX = (bp.x + bubble.windowSize() / 2f - lp.x).coerceIn(0f, w.toFloat())
        c.post { c.pivotY = if (below) 0f else c.height.toFloat() }
        wm.addView(c, lp)
        c.animate().alpha(1f).scaleX(1f).scaleY(1f).setDuration(280).setInterpolator(OvershootInterpolator(1.3f)).start()
        card = c
        restartCardTimer()
    }

    private fun restartCardTimer() {
        main.removeCallbacks(hideCardRunnable)
        val sec = OvozSettings.load(this).autoHideSec
        if (sec > 0) main.postDelayed(hideCardRunnable, sec * 1000L)
    }

    private fun hideCard(animated: Boolean = true) {
        main.removeCallbacks(hideCardRunnable)
        val c = card ?: return
        card = null
        cardClosedAt = System.currentTimeMillis()
        val remove = { try { wm.removeView(c) } catch (_: Exception) {} }
        if (animated) c.animate().alpha(0f).scaleX(0.9f).scaleY(0.9f).setDuration(160).withEndAction { remove() }.start()
        else remove()
        scheduleTuck()
    }

    private fun openApp(tab: String) {
        startActivity(Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra("tab", tab))
    }

    // ---------------------------------------------------------------- misc

    private fun haptic(light: Boolean = false) {
        if (!settings.haptics) return
        val v = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
        if (Build.VERSION.SDK_INT >= 29) {
            v.vibrate(VibrationEffect.createPredefined(if (light) VibrationEffect.EFFECT_TICK else VibrationEffect.EFFECT_HEAVY_CLICK))
        } else if (Build.VERSION.SDK_INT >= 26) {
            v.vibrate(VibrationEffect.createOneShot(if (light) 12 else 30, VibrationEffect.DEFAULT_AMPLITUDE))
        }
    }

    /** Called from Flutter when settings change. */
    fun applySettings() {
        settings = OvozSettings.load(this)
        val newSize = px(settings.bubbleSize.toFloat())
        if (newSize != bubble.sizePx) {
            bubble.sizePx = newSize
            bp.width = bubble.windowSize(); bp.height = bubble.windowSize()
            bp.x = dockX(onRight, tucked)
            bp.y = clampY(bp.y)
            safeUpdate()
            bubble.invalidate()
        }
        bubble.alpha = if (tucked) settings.idleOpacity.toFloat() else 1f
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (!running) return
        main.postDelayed({
            if (!running) return@postDelayed
            bp.x = dockX(onRight, tucked); bp.y = clampY(bp.y); safeUpdate()
        }, 200)
    }

    fun closeBubble(animated: Boolean) {
        if (closing) return
        if (recorder != null) { recorder?.stop(); recorder = null; recFile?.delete() }
        hideCard(animated = false)
        stage.mode = StageMode.NONE
        if (animated) {
            haptic()
            bubble.animate().scaleX(0f).scaleY(0f).alpha(0f).setDuration(220).withEndAction { stopSelf() }.start()
        } else stopSelf()
    }

    override fun onDestroy() {
        closing = true
        running = false
        instance = null
        main.removeCallbacksAndMessages(null)
        posAnim?.cancel()
        try { recorder?.stop() } catch (_: Exception) {}
        if (::bubble.isInitialized) try { wm.removeView(bubble) } catch (_: Exception) {}
        if (::stage.isInitialized) try { wm.removeView(stage) } catch (_: Exception) {}
        card?.let { try { wm.removeView(it) } catch (_: Exception) {} }
        io.shutdown()
        listener?.invoke("bubble")
        super.onDestroy()
    }
}
