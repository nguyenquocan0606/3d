package click.quocan.manage3d_fulfillment

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel

/**
 * Nhận mã từ đầu đọc của máy PDA ở chế độ **broadcast intent** (chế độ "bàn phím" thì Flutter tự bắt phím,
 * không cần đoạn này). Mỗi hãng PDA bắn một action + tên extra khác nhau — nghe sẵn các hãng hay gặp ở VN,
 * máy lạ thì vào cài đặt máy quét của PDA đặt action [ACTION_RIENG] + extra "data".
 */
class MainActivity : FlutterActivity() {
    private var receiver: BroadcastReceiver? = null

    companion object {
        const val ACTION_RIENG = "click.quocan.fulfillment.SCAN"

        /** action → các tên extra có thể chứa mã. */
        val NGUON: Map<String, List<String>> = mapOf(
            ACTION_RIENG to listOf("data", "barcode", "com.symbol.datawedge.data_string"),
            // Urovo / Chainway đời mới
            "android.intent.ACTION_DECODE_DATA" to listOf("barcode_string", "barcode"),
            // iData / Kaicom / nhiều máy Trung Quốc
            "android.intent.action.SCANRESULT" to listOf("value"),
            "com.android.scanner.broadcast" to listOf("scandata", "data"),
            "scan.rcv.message" to listOf("barocode", "barcode"),
            "com.scanner.broadcast" to listOf("data", "scannerdata"),
            // Seuic / AutoID
            "com.android.server.scannerservice.broadcast" to listOf("scannerdata"),
            // Honeywell
            "com.honeywell.decode.intent.action.EDIT_DATA" to listOf("data"),
            // Newland
            "nlscan.action.SCANNER_RESULT" to listOf("SCAN_BARCODE1"),
            // Sunmi
            "com.sunmi.scanner.ACTION_DATA_CODE_RECEIVED" to listOf("data"),
            // Zebra DataWedge (profile mặc định gửi intent này nếu đặt như hướng dẫn)
            "com.symbol.datawedge.api.RESULT_ACTION" to listOf("com.symbol.datawedge.data_string"),
            // M3 Mobile / Point Mobile
            "com.android.server.scannerservice.m3onekey" to listOf("m3scannerdata"),
            "device.scanner.EVENT" to listOf("EXTRA_EVENT_DECODE_VALUE"),
            "com.xcheng.scanner.action.BARCODE_DECODING_BROADCAST" to listOf("EXTRA_BARCODE_DECODING_DATA"),
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "fulfillment/pda_scan").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    huyNghe()
                    val r = object : BroadcastReceiver() {
                        override fun onReceive(context: Context?, intent: Intent?) {
                            val ma = docMa(intent) ?: return
                            events.success(ma)
                        }
                    }
                    val filter = IntentFilter().apply { NGUON.keys.forEach { addAction(it) } }
                    if (Build.VERSION.SDK_INT >= 33) {
                        registerReceiver(r, filter, Context.RECEIVER_EXPORTED)
                    } else {
                        @Suppress("UnspecifiedRegisterReceiverFlag")
                        registerReceiver(r, filter)
                    }
                    receiver = r
                }

                override fun onCancel(arguments: Any?) = huyNghe()
            },
        )
    }

    private fun docMa(intent: Intent?): String? {
        val i = intent ?: return null
        val extras = i.extras ?: return null
        for (k in NGUON[i.action].orEmpty()) {
            val v = extras.get(k)
            val s = when (v) {
                is String -> v
                is ByteArray -> String(v, Charsets.UTF_8)
                else -> null
            }
            if (!s.isNullOrBlank()) return s.trim()
        }
        return null
    }

    private fun huyNghe() {
        receiver?.let { runCatching { unregisterReceiver(it) } }
        receiver = null
    }

    override fun onDestroy() {
        huyNghe()
        super.onDestroy()
    }
}
