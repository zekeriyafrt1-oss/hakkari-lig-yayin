package com.hakkariligi.hakkari_lig

import android.content.Intent
import com.hakkariligi.hakkari_lig.camera.CameraActivity
import com.hakkariligi.hakkari_lig.director.DirectorActivity
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hakkari_lig/broadcast")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openDirector" -> {
                        val url = call.argument<String>("rtmpUrl").orEmpty().trimEnd('/')
                        val key = call.argument<String>("streamKey").orEmpty()
                        startActivity(Intent(this, DirectorActivity::class.java)
                            .putExtra(DirectorActivity.EXTRA_ENDPOINT, "$url/$key"))
                        result.success(null)
                    }
                    "openCamera" -> {
                        startActivity(Intent(this, CameraActivity::class.java)
                            .putExtra(CameraActivity.EXTRA_NAME, call.argument<String>("cameraName") ?: "Kamera"))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
