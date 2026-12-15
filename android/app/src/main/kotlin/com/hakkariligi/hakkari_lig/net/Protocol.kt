package com.hakkariligi.hakkari_lig.net

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import org.json.JSONObject
import java.net.Inet4Address
import java.net.InetAddress

/**
 * Ana telefon ile kamera telefonları arasındaki küçük UDP protokolü.
 *
 * - Kamera her 2 saniyede bir ana telefona "buradayım" der (DISCOVERY_PORT):
 *   {"t":"hk-cam","name":"Kamera 1","port":8554}
 * - Ana telefon, hangi kameranın yayında olduğunu kameralara bildirir (TALLY_PORT):
 *   {"t":"hk-tally","live":true}
 */
object Protocol {
    const val DISCOVERY_PORT = 47800
    const val TALLY_PORT = 47801
    const val RTSP_PORT = 8554

    fun announce(name: String, rtspPort: Int): ByteArray =
        JSONObject().put("t", "hk-cam").put("name", name).put("port", rtspPort)
            .toString().toByteArray()

    fun tally(live: Boolean): ByteArray =
        JSONObject().put("t", "hk-tally").put("live", live).toString().toByteArray()

    fun parse(bytes: ByteArray, length: Int): JSONObject? = try {
        JSONObject(String(bytes, 0, length))
    } catch (_: Exception) {
        null
    }

    /** Kamera telefonunun bağlı olduğu Wi-Fi'nin ağ geçidi = ana telefonun hotspot adresi. */
    fun wifiGateway(context: Context): InetAddress? {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        for (network in cm.allNetworks) {
            val caps = cm.getNetworkCapabilities(network) ?: continue
            if (!caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) continue
            val props = cm.getLinkProperties(network) ?: continue
            props.routes.firstOrNull { it.isDefaultRoute && it.gateway is Inet4Address }
                ?.gateway?.let { return it }
        }
        return null
    }

    /** Bu telefonun Wi-Fi üzerindeki IPv4 adresi (ekranda göstermek için). */
    fun wifiAddress(context: Context): String? {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        for (network in cm.allNetworks) {
            val caps = cm.getNetworkCapabilities(network) ?: continue
            if (!caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) continue
            val props = cm.getLinkProperties(network) ?: continue
            props.linkAddresses.firstOrNull { it.address is Inet4Address }
                ?.let { return it.address.hostAddress }
        }
        return null
    }
}
