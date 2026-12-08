package com.adfayafathinarya.xboost

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val channel = "xboost/native"
    private val reqCapture = 4242

    // Data "Mulai" yang menunggu jawaban dialog rekam layar (untuk menghitung FPS)
    private var pkgWaiting = ""
    private var resultWaiting: MethodChannel.Result? = null
    private var pendingBase: Map<String, Any> = emptyMap()
    private var pendingRoute: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingRoute = intent?.getStringExtra("route")
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        pendingRoute = intent.getStringExtra("route")
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != reqCapture) return
        val res = resultWaiting ?: return
        resultWaiting = null
        val granted = resultCode == Activity.RESULT_OK && data != null
        val serviceOn = Booster.startOverlay(
            this, pkgWaiting, true, true,
            if (granted) resultCode else 0, if (granted) data else null
        )
        res.success(pendingBase + mapOf("overlayOn" to serviceOn, "fpsOn" to (serviceOn && granted)))
    }

    @Suppress("DEPRECATION")
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel)
        MusicOverlayService.channel = ch
        ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "musicConfig" -> {
                        MusicOverlayService.configure(
                            this,
                            call.argument<Boolean>("bubble") ?: false,
                            call.argument<Boolean>("lyrics") ?: false
                        )
                        result.success(true)
                    }

                    "musicState" -> {
                        MusicOverlayService.setState(
                            call.argument<String>("title") ?: "",
                            call.argument<String>("artist") ?: "",
                            call.argument<Boolean>("playing") ?: false
                        )
                        result.success(true)
                    }

                    "musicVisible" -> {
                        MusicOverlayService.setVisible(call.argument<Boolean>("visible") ?: true)
                        result.success(true)
                    }

                    "lyricLine" -> {
                        MusicOverlayService.pushLyric(call.argument<String>("text") ?: "")
                        result.success(true)
                    }

                    "musicResults" -> {
                        val items = call.argument<List<Map<String, Any?>>>("items") ?: emptyList()
                        MusicOverlayService.pushResults(items.map {
                            Pair((it["title"] as? String) ?: "", (it["artist"] as? String) ?: "")
                        })
                        result.success(true)
                    }

                    "consumeRoute" -> {
                        val r = pendingRoute
                        pendingRoute = null
                        result.success(r)
                    }

                    "permissions" -> result.success(Perms.status(this))

                    "openPermission" -> {
                        Perms.open(this, call.argument<String>("name") ?: "")
                        result.success(true)
                    }

                    "apps" -> Thread {
                        val list = try { Booster.listApps(this) } catch (_: Exception) { emptyList() }
                        runOnUiThread { result.success(list) }
                    }.start()

                    "stats" -> Thread {
                        val st = try { Booster.stats(this) } catch (_: Exception) { emptyMap<String, Any>() }
                        runOnUiThread { result.success(st) }
                    }.start()

                    "playtime" -> {
                        val pkg = call.argument<String>("package") ?: ""
                        Thread {
                            val t = Booster.playTimeSec(this, pkg)
                            runOnUiThread { result.success(t) }
                        }.start()
                    }

                    "boost" -> {
                        val pkg = call.argument<String>("package") ?: ""
                        if (resultWaiting != null) {
                            result.success(mapOf<String, Any>())
                            return@setMethodCallHandler
                        }
                        Thread {
                            // Fokus game: tutup proses latar belakang + Jangan Ganggu,
                            // lalu minta izin rekam layar (untuk hitung FPS) dan nyalakan overlay.
                            val before = Booster.availMb(this)
                            val killed = Booster.cleanRam(this, pkg)
                            Thread.sleep(900)
                            val after = Booster.availMb(this)
                            val dndOn = Booster.enableDnd(this)
                            val canDraw = Perms.status(this)["overlay"] == true
                            val base = mapOf<String, Any>(
                                "freedMb" to maxOf(0L, after - before),
                                "killed" to killed,
                                "dndOn" to dndOn
                            )
                            runOnUiThread {
                                if (!canDraw) {
                                    Booster.startOverlay(this, pkg, true, false)
                                    result.success(base + mapOf("overlayOn" to false, "fpsOn" to false))
                                } else {
                                    pkgWaiting = pkg
                                    pendingBase = base
                                    resultWaiting = result
                                    try {
                                        val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE)
                                            as MediaProjectionManager
                                        startActivityForResult(mpm.createScreenCaptureIntent(), reqCapture)
                                    } catch (_: Exception) {
                                        // Dialog tidak bisa dibuka: overlay tetap jalan, FPS "--"
                                        resultWaiting = null
                                        val on = Booster.startOverlay(this, pkg, true, true)
                                        result.success(base + mapOf("overlayOn" to on, "fpsOn" to false))
                                    }
                                }
                            }
                        }.start()
                    }

                    "openUrl" -> {
                        val ok = try {
                            startActivity(
                                Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url") ?: ""))
                                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            )
                            true
                        } catch (_: Exception) {
                            false
                        }
                        result.success(ok)
                    }

                    "launch" -> result.success(Booster.launchApp(this, call.argument<String>("package") ?: ""))

                    "stopBoost" -> {
                        Booster.stopAll(this)
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
