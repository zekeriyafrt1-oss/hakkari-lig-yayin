package com.hakkariligi.hakkari_lig.camera

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.TextView
import com.hakkariligi.hakkari_lig.net.Protocol
import com.pedro.common.ConnectChecker
import com.pedro.encoder.input.sources.audio.MicrophoneSource
import com.pedro.encoder.input.sources.video.Camera2Source
import com.pedro.rtspserver.RtspServerStream
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.net.SocketTimeoutException
import kotlin.concurrent.thread

/**
 * Kamera telefonu: arka kameradan görüntüyü yerel ağda RTSP ile yayınlar
 * ve kendini ana telefona tanıtır. Ana telefon bu kamerayı yayına aldığında
 * ekranın kenarı kırmızı yanar.
 */
class CameraActivity : Activity(), ConnectChecker {

    companion object {
        const val EXTRA_NAME = "cameraName"
        private const val PERMISSION_REQUEST = 10
    }

    private lateinit var surfaceView: SurfaceView
    private lateinit var status: TextView
    private lateinit var frame: FrameLayout
    private lateinit var stream: RtspServerStream
    private lateinit var cameraName: String

    @Volatile private var running = false
    private var announceThread: Thread? = null
    private var tallyThread: Thread? = null
    private var tallySocket: DatagramSocket? = null
    @Volatile private var lastTally = 0L
    @Volatile private var onAir = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        cameraName = intent.getStringExtra(EXTRA_NAME) ?: "Kamera"

        frame = FrameLayout(this).apply { setPadding(12, 12, 12, 12) }
        surfaceView = SurfaceView(this)
        status = TextView(this).apply {
            setTextColor(Color.WHITE)
            setBackgroundColor(0x88000000.toInt())
            textSize = 16f
            setPadding(24, 12, 24, 12)
        }
        frame.addView(surfaceView, FrameLayout.LayoutParams(-1, -1))
        frame.addView(status, FrameLayout.LayoutParams(-2, -2, Gravity.TOP or Gravity.START))
        setContentView(frame)
        setTally(false)

        if (hasPermissions()) setup() else requestPermissions(
            arrayOf(Manifest.permission.CAMERA, Manifest.permission.RECORD_AUDIO), PERMISSION_REQUEST
        )
    }

    private fun hasPermissions() =
        checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED &&
            checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (hasPermissions()) setup() else {
            status.text = "Kamera ve mikrofon izni gerekli"
        }
    }

    private fun setup() {
        stream = RtspServerStream(this, Protocol.RTSP_PORT, this, Camera2Source(this), MicrophoneSource())
        // 720p, 2.5 Mbps, her saniye anahtar kare: ana telefon geçişte hızlı görüntü alır.
        val prepared = try {
            stream.prepareVideo(1280, 720, 2_500_000, fps = 30, iFrameInterval = 1, rotation = 0) &&
                stream.prepareAudio(44100, false, 64_000)
        } catch (e: IllegalArgumentException) {
            false
        }
        if (!prepared) {
            status.text = "Bu telefon 720p yayını desteklemiyor"
            return
        }
        surfaceView.holder.addCallback(object : SurfaceHolder.Callback {
            override fun surfaceCreated(holder: SurfaceHolder) {
                if (!stream.isOnPreview) stream.startPreview(surfaceView)
                if (!stream.isStreaming) stream.startStream()
            }
            override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
                stream.getGlInterface().setPreviewResolution(width, height)
            }
            override fun surfaceDestroyed(holder: SurfaceHolder) {
                if (stream.isOnPreview) stream.stopPreview()
            }
        })
        running = true
        startAnnouncing()
        startTallyListener()
    }

    private fun startAnnouncing() {
        announceThread = thread(name = "announce") {
            DatagramSocket().use { socket ->
                socket.broadcast = true
                val payload = Protocol.announce(cameraName, Protocol.RTSP_PORT)
                while (running) {
                    val gateway = Protocol.wifiGateway(this)
                    val targets = listOfNotNull(gateway, InetAddress.getByName("255.255.255.255"))
                    for (target in targets) {
                        try {
                            socket.send(DatagramPacket(payload, payload.size, target, Protocol.DISCOVERY_PORT))
                        } catch (_: Exception) {
                        }
                    }
                    // Ana telefondan 6 sn haber yoksa yayında değiliz.
                    if (onAir && System.currentTimeMillis() - lastTally > 6000) {
                        onAir = false
                        runOnUiThread { setTally(false) }
                    }
                    val ip = Protocol.wifiAddress(this)
                    runOnUiThread {
                        status.text = buildString {
                            append(cameraName)
                            append(if (onAir) "  ●  YAYINDA" else "  ·  hazır")
                            append(if (gateway == null) "\nAna telefonun hotspot'una bağlanın" else "\nAna telefon: ${gateway.hostAddress}")
                            if (ip != null) append("  ·  Bu telefon: $ip")
                        }
                    }
                    Thread.sleep(2000)
                }
            }
        }
    }

    private fun startTallyListener() {
        tallyThread = thread(name = "tally") {
            try {
                val socket = DatagramSocket(Protocol.TALLY_PORT).also { tallySocket = it }
                socket.soTimeout = 1000
                val buf = ByteArray(512)
                while (running) {
                    val packet = DatagramPacket(buf, buf.size)
                    try {
                        socket.receive(packet)
                    } catch (_: SocketTimeoutException) {
                        continue
                    }
                    val msg = Protocol.parse(packet.data, packet.length) ?: continue
                    if (msg.optString("t") != "hk-tally") continue
                    lastTally = System.currentTimeMillis()
                    val live = msg.optBoolean("live")
                    if (live != onAir) {
                        onAir = live
                        runOnUiThread { setTally(live) }
                    }
                }
            } catch (_: Exception) {
            } finally {
                tallySocket?.close()
            }
        }
    }

    private fun setTally(live: Boolean) {
        frame.background = GradientDrawable().apply {
            setColor(Color.BLACK)
            setStroke(24, if (live) Color.RED else Color.DKGRAY)
        }
    }

    override fun onDestroy() {
        running = false
        tallySocket?.close()
        if (::stream.isInitialized) {
            if (stream.isStreaming) stream.stopStream()
            if (stream.isOnPreview) stream.stopPreview()
            stream.release()
        }
        super.onDestroy()
    }

    // ConnectChecker: RTSP sunucusu olayları
    override fun onConnectionStarted(url: String) {}
    override fun onConnectionSuccess() {}
    override fun onConnectionFailed(reason: String) {
        runOnUiThread { status.text = "Sunucu hatası: $reason" }
    }
    override fun onNewBitrate(bitrate: Long) {}
    override fun onDisconnect() {}
    override fun onAuthError() {}
    override fun onAuthSuccess() {}
}
