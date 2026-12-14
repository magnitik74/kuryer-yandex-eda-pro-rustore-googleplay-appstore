package fast.courier.job

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.util.Log
import android.view.View
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.WebView
import com.google.android.gms.auth.api.phone.SmsRetriever
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Status
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Handles Google SMS User Consent API (zero READ_SMS permission required),
 * WebView renderer priority protection (prevents HyperOS/MIUI background kill),
 * and immediate CookieManager disk flush when switching apps.
 */
class SmsConsentHandler(
    private val activity: Activity,
    private val channel: MethodChannel
) {
    companion object {
        private const val TAG = "SmsConsentHandler"
        private const val CHANNEL_NAME = "fast.courier.job/sms_consent"
        const val REQ_USER_CONSENT = 9201

        fun register(flutterEngine: FlutterEngine, activity: Activity): SmsConsentHandler {
            val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
            val handler = SmsConsentHandler(activity, channel)
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "startListening" -> {
                        handler.startListening()
                        result.success(true)
                    }
                    "stopListening" -> {
                        handler.stopListening()
                        result.success(true)
                    }
                    "flushCookies" -> {
                        handler.flushCookies()
                        result.success(true)
                    }
                    "protectWebViewRenderer" -> {
                        val updated = handler.protectWebViewRenderer()
                        result.success(updated)
                    }
                    else -> result.notImplemented()
                }
            }
            return handler
        }
    }

    private var receiverRegistered = false

    private val smsReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (SmsRetriever.SMS_RETRIEVED_ACTION != intent.action) return
            val extras = intent.extras ?: return
            val status: Status? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                extras.getParcelable(SmsRetriever.EXTRA_STATUS, Status::class.java)
            } else {
                @Suppress("DEPRECATION")
                extras.getParcelable(SmsRetriever.EXTRA_STATUS)
            }

            when (status?.statusCode) {
                CommonStatusCodes.SUCCESS -> {
                    val consentIntent: Intent? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        extras.getParcelable(SmsRetriever.EXTRA_CONSENT_INTENT, Intent::class.java)
                    } else {
                        @Suppress("DEPRECATION")
                        extras.getParcelable(SmsRetriever.EXTRA_CONSENT_INTENT)
                    }
                    if (consentIntent != null) {
                        try {
                            activity.startActivityForResult(consentIntent, REQ_USER_CONSENT)
                        } catch (e: ActivityNotFoundException) {
                            Log.w(TAG, "Consent UI not found: ${e.message}")
                        }
                    }
                }
                CommonStatusCodes.TIMEOUT -> {
                    // 5-minute window expired; silently ignore
                }
            }
        }
    }

    fun startListening() {
        try {
            if (!receiverRegistered) {
                val filter = IntentFilter(SmsRetriever.SMS_RETRIEVED_ACTION)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    activity.registerReceiver(
                        smsReceiver,
                        filter,
                        SmsRetriever.SEND_PERMISSION,
                        null,
                        Context.RECEIVER_EXPORTED
                    )
                } else {
                    @Suppress("UnspecifiedRegisterReceiverFlag")
                    activity.registerReceiver(smsReceiver, filter, SmsRetriever.SEND_PERMISSION, null)
                }
                receiverRegistered = true
            }
            SmsRetriever.getClient(activity)
                .startSmsUserConsent(null)
                .addOnFailureListener { e ->
                    // Devices without Google Play Services (e.g. Huawei HMS) safely fall back
                    Log.d(TAG, "SMS User Consent unavailable: ${e.message}")
                }
        } catch (e: Exception) {
            Log.w(TAG, "startListening failed: ${e.message}")
        }
    }

    fun stopListening() {
        if (receiverRegistered) {
            try {
                activity.unregisterReceiver(smsReceiver)
            } catch (_: Exception) {
            }
            receiverRegistered = false
        }
    }

    fun handleActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQ_USER_CONSENT) return false
        if (resultCode == Activity.RESULT_OK && data != null) {
            val message = data.getStringExtra(SmsRetriever.EXTRA_SMS_MESSAGE) ?: ""
            val code = extractOtpCode(message)
            if (code != null) {
                activity.runOnUiThread {
                    channel.invokeMethod(
                        "onSmsCodeReceived",
                        mapOf("code" to code, "message" to message)
                    )
                }
            }
        }
        // Re-arm once in case user requests a resend SMS
        if (receiverRegistered) {
            try {
                SmsRetriever.getClient(activity).startSmsUserConsent(null)
            } catch (_: Exception) {
            }
        }
        return true
    }

    private fun extractOtpCode(message: String): String? {
        // Match standalone 4 to 6 digit OTP code
        val match = Regex("""(?<!\d)(\d{4,6})(?!\d)""").find(message)
        return match?.groupValues?.getOrNull(1)
    }

    fun flushCookies() {
        try {
            CookieManager.getInstance().flush()
        } catch (e: Exception) {
            Log.w(TAG, "flushCookies failed: ${e.message}")
        }
    }

    fun protectWebViewRenderer(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        var protectedCount = 0
        try {
            val root = activity.window?.decorView ?: return false
            fun walk(view: View) {
                if (view is WebView) {
                    view.setRendererPriorityPolicy(WebView.RENDERER_PRIORITY_IMPORTANT, false)
                    protectedCount++
                } else if (view is ViewGroup) {
                    for (i in 0 until view.childCount) {
                        walk(view.getChildAt(i))
                    }
                }
            }
            walk(root)
        } catch (e: Exception) {
            Log.w(TAG, "protectWebViewRenderer failed: ${e.message}")
        }
        return protectedCount > 0
    }
}
