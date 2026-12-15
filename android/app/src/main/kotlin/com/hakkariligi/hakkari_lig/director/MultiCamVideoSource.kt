package com.hakkariligi.hakkari_lig.director

import android.content.Context
import android.graphics.SurfaceTexture
import android.os.Handler
import android.os.Looper
import android.view.Surface
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.rtsp.RtspMediaSource
import com.pedro.encoder.input.sources.OrientationConfig
import com.pedro.encoder.input.sources.OrientationForced
import com.pedro.encoder.input.sources.video.VideoSource

/**
 * Birden çok kamera telefonunun RTSP görüntüsünü aynı anda çözer.
 * Seçili kamera yayın kodlayıcısının yüzeyine, diğerleri kendi önizleme
 * yüzeylerine çizilir. Oynatıcılar sürekli çalıştığı için geçiş anında olur.
 *
 * Tüm oynatıcı işlemleri ana iş parçacığında yapılır.
 */
@OptIn(UnstableApi::class)
class MultiCamVideoSource(private val context: Context) : VideoSource() {

    enum class FeedState { CONNECTING, PLAYING, ERROR }

    interface Listener {
        fun onFeedState(id: String, state: FeedState)
    }

    private class Feed(val id: String, val url: String, val player: ExoPlayer) {
        var preview: Surface? = null
        var state = FeedState.CONNECTING
    }

    private val main = Handler(Looper.getMainLooper())
    private val feeds = LinkedHashMap<String, Feed>()
    private var encoderSurface: Surface? = null
    private var running = false

    var listener: Listener? = null
    var activeId: String? = null
        private set

    val feedIds: List<String> get() = feeds.keys.toList()

    override fun create(width: Int, height: Int, fps: Int, rotation: Int): Boolean = true

    override fun start(surfaceTexture: SurfaceTexture) {
        this.surfaceTexture = surfaceTexture
        main.post {
            surfaceTexture.setDefaultBufferSize(width, height)
            encoderSurface = Surface(surfaceTexture)
            running = true
            activeId?.let { feeds[it]?.player?.setVideoSurface(encoderSurface) }
        }
    }

    override fun stop() {
        main.post {
            running = false
            activeId?.let { id -> feeds[id]?.let { it.player.setVideoSurface(it.preview) } }
            encoderSurface?.release()
            encoderSurface = null
        }
    }

    override fun release() {
        main.post {
            feeds.values.forEach { it.player.release() }
            feeds.clear()
        }
    }

    override fun isRunning(): Boolean = running

    override fun getOrientationConfig() = OrientationConfig(forced = OrientationForced.LANDSCAPE)

    /** Yeni kamera ekler ya da adresi değiştiyse yeniden bağlanır. */
    fun addOrUpdateFeed(id: String, url: String) = main.post {
        val existing = feeds[id]
        if (existing != null && existing.url == url) return@post
        val preview = existing?.preview
        existing?.player?.release()
        val feed = Feed(id, url, buildPlayer(id, url))
        feed.preview = preview
        feeds[id] = feed
        attachSurfaces()
    }

    fun removeFeed(id: String) = main.post {
        feeds.remove(id)?.player?.release()
        if (activeId == id) activeId = null
    }

    /** Önizleme yüzeyini ayarlar (TextureView hazır olunca ya da yok olunca). */
    fun setPreviewSurface(id: String, surface: Surface?) = main.post {
        val feed = feeds[id] ?: return@post
        feed.preview = surface
        if (id != activeId || encoderSurface == null) feed.player.setVideoSurface(surface)
    }

    /** Yayındaki kamerayı değiştirir. */
    fun switchTo(id: String) = main.post {
        if (!feeds.containsKey(id) || activeId == id) return@post
        activeId = id
        attachSurfaces()
    }

    private fun attachSurfaces() {
        for (feed in feeds.values) {
            val target = if (feed.id == activeId && encoderSurface != null) encoderSurface else feed.preview
            feed.player.setVideoSurface(target)
        }
    }

    private fun buildPlayer(id: String, url: String): ExoPlayer {
        // Düşük gecikme için küçük tampon.
        val loadControl = DefaultLoadControl.Builder()
            .setBufferDurationsMs(300, 1500, 100, 300)
            .setPrioritizeTimeOverSizeThresholds(true)
            .build()
        val player = ExoPlayer.Builder(context).setLoadControl(loadControl).build()
        // Ses ana telefonun mikrofonundan gelir; kameraların sesini çözme.
        player.trackSelectionParameters = player.trackSelectionParameters.buildUpon()
            .setTrackTypeDisabled(C.TRACK_TYPE_AUDIO, true)
            .build()
        player.volume = 0f
        val source = RtspMediaSource.Factory()
            .setForceUseRtpTcp(true)
            .setTimeoutMs(4000)
            .createMediaSource(MediaItem.fromUri(url))
        player.setMediaSource(source)
        player.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(playbackState: Int) {
                if (playbackState == Player.STATE_READY) update(id, FeedState.PLAYING)
            }

            override fun onPlayerError(error: PlaybackException) {
                update(id, FeedState.ERROR)
                // Kamera koptuysa 2 sn sonra yeniden dene.
                main.postDelayed({
                    if (feeds[id]?.player === player) {
                        update(id, FeedState.CONNECTING)
                        player.prepare()
                        player.play()
                    }
                }, 2000)
            }
        })
        player.prepare()
        player.play()
        return player
    }

    private fun update(id: String, state: FeedState) {
        val feed = feeds[id] ?: return
        if (feed.state == state) return
        feed.state = state
        listener?.onFeedState(id, state)
    }
}
