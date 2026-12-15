package com.hakkariligi.hakkari_lig.director

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.SurfaceTexture
import android.graphics.drawable.GradientDrawable
import android.net.wifi.WifiManager
import android.os.Bundle
import android.view.Gravity
import android.view.Surface
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.TextureView
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import com.hakkariligi.hakkari_lig.net.Protocol
import com.pedro.common.ConnectChecker
import com.pedro.encoder.input.sources.audio.MicrophoneSource
import com.pedro.library.generic.GenericStream
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.net.SocketTimeoutException
import kotlin.concurrent.thread

/**
 * Ana telefon (yönetmen): kamera telefonlarını bulur, küçük önizlemelerini gösterir,
 * dokunulan kamerayı yayına alır ve sonucu RTMP ile YouTube'a gönderir.
 */
class DirectorActivity : Activity(), ConnectChecker, MultiCamVideoSource.Listener {

    companion object {
        const val EXTRA_ENDPOINT = "endpoint"
        private const val SLOT_COUNT = 4
        private const val PERMISSION_REQUEST = 11
    }

    private class Slot(val index: Int, val frame: FrameLayout, val texture: TextureView, val label: TextView) {
        var cameraId: String? = null
        var address: InetAddress? = null
        var surface: Surface? = null
        var lastSeen = 0L
        var state = MultiCamVideoSource.FeedState.CONNECTING
    }

    private lateinit var endpoint: String
    private lateinit var source: MultiCamVideoSource
    private lateinit var stream: GenericStream
    private lateinit var program: SurfaceView
    private lateinit var status: TextView
    private lateinit var goLive: Button
    private val slots = mutableListOf<Slot>()

    @Volatile private var running = false
    private var discoverySocket: DatagramSocket? = null
    private var multicastLock: WifiManager.MulticastLock? = null
    private var prepared = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        endpoint = intent.getStringExtra(EXTRA_ENDPOINT).orEmpty()
        buildUi()
        if (hasPermissions()) setup() else requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), PERMISSION_REQUEST)
    }

    private fun hasPermissions() =
        checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (hasPermissions()) setup() else status.text = "Mikrofon izni gerekli"
    }

    private fun buildUi() {
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setBackgroundColor(Color.BLACK)
        }

        val left = FrameLayout(this)
        program = SurfaceView(this)
        status = TextView(this).apply {
            setTextColor(Color.WHITE)
            setBackgroundColor(0x99000000.toInt())
            textSize = 14f
            setPadding(20, 10, 20, 10)
            text = "Kamera telefonları bekleniyor…"
        }
        goLive = Button(this).apply {
            text = "YAYINI BAŞLAT"
            setOnClickListener { toggleStream() }
        }
        left.addView(program, FrameLayout.LayoutParams(-1, -1))
        left.addView(status, FrameLayout.LayoutParams(-2, -2, Gravity.TOP or Gravity.START))
        left.addView(goLive, FrameLayout.LayoutParams(-2, -2, Gravity.BOTTOM or Gravity.END).apply { setMargins(16, 16, 16, 16) })
        root.addView(left, LinearLayout.LayoutParams(0, -1, 2f))

        val right = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        repeat(SLOT_COUNT) { i ->
            val frame = FrameLayout(this).apply { setPadding(6, 6, 6, 6) }
            val texture = TextureView(this)
            val label = TextView(this).apply {
                setTextColor(Color.WHITE)
                setBackgroundColor(0x99000000.toInt())
                textSize = 12f
                setPadding(12, 4, 12, 4)
                text = "Kamera ${i + 1}: yok"
            }
            frame.addView(texture, FrameLayout.LayoutParams(-1, -1))
            frame.addView(label, FrameLayout.LayoutParams(-2, -2, Gravity.BOTTOM or Gravity.START))
            val slot = Slot(i, frame, texture, label)
            texture.surfaceTextureListener = object : TextureView.SurfaceTextureListener {
                override fun onSurfaceTextureAvailable(st: SurfaceTexture, w: Int, h: Int) {
                    slot.surface = Surface(st)
                    slot.cameraId?.let { source.setPreviewSurface(it, slot.surface) }
                }
                override fun onSurfaceTextureSizeChanged(st: SurfaceTexture, w: Int, h: Int) {}
                override fun onSurfaceTextureDestroyed(st: SurfaceTexture): Boolean {
                    slot.cameraId?.let { source.setPreviewSurface(it, null) }
                    slot.surface?.release()
                    slot.surface = null
                    return true
                }
                override fun onSurfaceTextureUpdated(st: SurfaceTexture) {}
            }
            frame.setOnClickListener { slot.cameraId?.let { switchTo(it) } }
            slots += slot
            right.addView(frame, LinearLayout.LayoutParams(-1, 0, 1f))
        }
        root.addView(right, LinearLayout.LayoutParams(0, -1, 1f))
        setContentView(root)
        refreshSlots()
    }

    private fun setup() {
        source = MultiCamVideoSource(this).also { it.listener = this }
        stream = GenericStream(this, this, source, MicrophoneSource())
        stream.getStreamClient().setReTries(30)
        // YouTube önerisi: 720p30 için 1,5-4 Mbps, anahtar kare aralığı 2 sn.
        prepared = try {
            stream.prepareVideo(1280, 720, 2_500_000, fps = 30, iFrameInterval = 2, rotation = 0) &&
                stream.prepareAudio(44100, true, 128_000)
        } catch (e: IllegalArgumentException) {
            false
        }
        if (!prepared) {
            status.text = "Bu telefon 720p kodlamayı desteklemiyor"
            return
        }
        program.holder.addCallback(object : SurfaceHolder.Callback {
            override fun surfaceCreated(holder: SurfaceHolder) {
                if (!stream.isOnPreview) stream.startPreview(program)
            }
            override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
                stream.getGlInterface().setPreviewResolution(width, height)
            }
            override fun surfaceDestroyed(holder: SurfaceHolder) {
                if (stream.isOnPreview) stream.stopPreview()
            }
        })
        val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
        multicastLock = wifi.createMulticastLock("hakkari-discovery").apply { setReferenceCounted(false); acquire() }
        running = true
        startDiscovery()
        startTally()
    }

    // --- Kamera bulma ---

    private fun startDiscovery() = thread(name = "discovery") {
        try {
            val socket = DatagramSocket(null).apply {
                reuseAddress = true
                broadcast = true
                soTimeout = 1000
                bind(java.net.InetSocketAddress(Protocol.DISCOVERY_PORT))
            }
            discoverySocket = socket
            val buf = ByteArray(1024)
            while (running) {
                val packet = DatagramPacket(buf, buf.size)
                try {
                    socket.receive(packet)
                } catch (_: SocketTimeoutException) {
                    runOnUiThread { refreshSlots() }
                    continue
                }
                val msg = Protocol.parse(packet.data, packet.length) ?: continue
                if (msg.optString("t") != "hk-cam") continue
                val name = msg.optString("name")
                if (name.isBlank()) continue
                val port = msg.optInt("port", Protocol.RTSP_PORT)
                val address = packet.address
                runOnUiThread { onCameraSeen(name, address, port) }
            }
        } catch (e: Exception) {
            runOnUiThread { status.text = "Kamera arama başlatılamadı: ${e.message}" }
        }
    }

    private fun onCameraSeen(name: String, address: InetAddress, port: Int) {
        val slot = slots.firstOrNull { it.cameraId == name }
            ?: preferredSlot(name)?.takeIf { it.cameraId == null }
            ?: slots.firstOrNull { it.cameraId == null }
            ?: return
        val isNew = slot.cameraId == null
        slot.cameraId = name
        slot.lastSeen = System.currentTimeMillis()
        if (isNew || slot.address != address) {
            slot.address = address
            source.addOrUpdateFeed(name, "rtsp://${address.hostAddress}:$port/kamera")
            source.setPreviewSurface(name, slot.surface)
            if (source.activeId == null) switchTo(name)
        }
        refreshSlots()
    }

    /** "Kamera 3" adlı telefon 3. kutuya yerleşsin. */
    private fun preferredSlot(name: String): Slot? =
        Regex("(\\d+)").find(name)?.groupValues?.get(1)?.toIntOrNull()
            ?.let { slots.getOrNull(it - 1) }

    // --- Geçiş ve tally ---

    private fun switchTo(id: String) {
        source.switchTo(id)
        // switchTo ana iş parçacığında sıraya alınır; arayüzü hemen güncelle.
        program.post { refreshSlots() }
        if (stream.isStreaming) stream.requestKeyframe()
    }

    private fun startTally() = thread(name = "tally") {
        DatagramSocket().use { socket ->
            while (running) {
                val active = source.activeId
                val live = this::stream.isInitialized && stream.isStreaming
                for (slot in slots.toList()) {
                    val address = slot.address ?: continue
                    val payload = Protocol.tally(live && slot.cameraId == active)
                    try {
                        socket.send(DatagramPacket(payload, payload.size, address, Protocol.TALLY_PORT))
                    } catch (_: Exception) {
                    }
                }
                Thread.sleep(1000)
            }
        }
    }

    private fun refreshSlots() {
        val now = System.currentTimeMillis()
        val active = if (this::source.isInitialized) source.activeId else null
        for (slot in slots) {
            val id = slot.cameraId
            val onAir = id != null && id == active
            val lost = id != null && now - slot.lastSeen > 10_000
            slot.label.text = when {
                id == null -> "Kamera ${slot.index + 1}: yok"
                onAir -> "● $id  YAYINDA"
                lost || slot.state == MultiCamVideoSource.FeedState.ERROR -> "$id  bağlantı yok"
                slot.state == MultiCamVideoSource.FeedState.CONNECTING -> "$id  bağlanıyor…"
                else -> "$id  (geçmek için dokun)"
            }
            slot.frame.background = GradientDrawable().apply {
                setColor(Color.BLACK)
                setStroke(8, if (onAir) Color.RED else Color.DKGRAY)
            }
        }
        val count = slots.count { it.cameraId != null }
        if (!this::stream.isInitialized || !stream.isStreaming) {
            status.text = if (count == 0) "Kamera telefonları bekleniyor…" else "$count kamera bağlı · yayın kapalı"
        }
    }

    override fun onFeedState(id: String, state: MultiCamVideoSource.FeedState) {
        slots.firstOrNull { it.cameraId == id }?.state = state
        refreshSlots()
    }

    // --- Yayın ---

    private fun toggleStream() {
        if (!prepared) return
        if (stream.isStreaming) {
            stream.stopStream()
            goLive.text = "YAYINI BAŞLAT"
            refreshSlots()
            return
        }
        if (source.activeId == null) {
            Toast.makeText(this, "Önce bir kamera bağlanmalı", Toast.LENGTH_SHORT).show()
            return
        }
        if (!endpoint.startsWith("rtmp")) {
            Toast.makeText(this, "Yayın adresi geçersiz", Toast.LENGTH_LONG).show()
            return
        }
        stream.startStream(endpoint)
        goLive.text = "YAYINI DURDUR"
        status.text = "YouTube'a bağlanıyor…"
    }

    override fun onConnectionStarted(url: String) {}

    override fun onConnectionSuccess() {
        runOnUiThread { status.text = "● CANLI · YouTube'a gönderiliyor" }
    }

    override fun onConnectionFailed(reason: String) {
        runOnUiThread {
            if (stream.getStreamClient().reTry(3000, reason, null)) {
                status.text = "Bağlantı koptu, yeniden deneniyor… ($reason)"
            } else {
                status.text = "Yayın durdu: $reason"
                stream.stopStream()
                goLive.text = "YAYINI BAŞLAT"
            }
        }
    }

    override fun onNewBitrate(bitrate: Long) {
        runOnUiThread {
            if (stream.isStreaming) status.text = "● CANLI · ${bitrate / 1000} kbps"
        }
    }

    override fun onDisconnect() {
        runOnUiThread { refreshSlots() }
    }

    override fun onAuthError() {
        runOnUiThread { status.text = "YouTube yayın anahtarı reddedildi" }
    }

    override fun onAuthSuccess() {}

    override fun onDestroy() {
        running = false
        discoverySocket?.close()
        multicastLock?.release()
        if (this::stream.isInitialized) {
            if (stream.isStreaming) stream.stopStream()
            if (stream.isOnPreview) stream.stopPreview()
            stream.release()
        }
        if (this::source.isInitialized) source.release()
        super.onDestroy()
    }
}
