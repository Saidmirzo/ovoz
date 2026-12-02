package uz.ovoz.ovoz

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uz.ovoz/native")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "canDrawOverlays" -> result.success(canOverlay())
                "requestOverlay" -> {
                    startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName")))
                    result.success(null)
                }
                "isBubbleRunning" -> result.success(BubbleService.running)
                "startBubble" -> {
                    if (!canOverlay()) { result.success(false); return@setMethodCallHandler }
                    val i = Intent(this, BubbleService::class.java)
                    if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
                    result.success(true)
                }
                "stopBubble" -> {
                    BubbleService.instance?.closeBubble(animated = true)
                        ?: stopService(Intent(this, BubbleService::class.java))
                    result.success(null)
                }
                "settingsChanged" -> { BubbleService.instance?.applySettings(); result.success(null) }
                "moveToBackground" -> { moveTaskToBack(true); result.success(null) }
                "initialTab" -> { result.success(intent?.getStringExtra("tab")); intent?.removeExtra("tab") }
                else -> result.notImplemented()
            }
        }
        BubbleService.listener = { event -> runOnUiThread { channel?.invokeMethod("event", event) } }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleTestFile(intent)
        intent.getStringExtra("tab")?.let { channel?.invokeMethod("openTab", it) }
    }

    override fun onResume() {
        super.onResume()
        channel?.invokeMethod("event", "resume")
    }

    override fun onDestroy() {
        BubbleService.listener = null
        channel = null
        super.onDestroy()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleTestFile(intent)
    }

    /** Debug builds only: `am start ... --es testFile <path>` pushes a WAV through the bubble pipeline. */
    private fun handleTestFile(i: Intent?) {
        val path = i?.getStringExtra("testFile") ?: return
        if ((applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) == 0) return
        i.removeExtra("testFile")
        startService(Intent(this, BubbleService::class.java).setAction("uz.ovoz.action.TEST_FILE").putExtra("path", path).putExtra("ext", i.getStringExtra("ext")))
        moveTaskToBack(true)
    }

    private fun canOverlay() = Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(this)
}
