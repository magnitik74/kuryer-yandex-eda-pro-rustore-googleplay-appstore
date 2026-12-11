package fast.courier.job

import android.app.Activity
import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Google Play-only native bridge (zero RuStore dependencies).
 */
object StoreBridgeHandler {
    private const val CHANNEL = "fast.courier.job/store_bridge"

    fun register(flutterEngine: FlutterEngine, activity: Activity) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestReview" -> {
                        // Handled directly via in_app_review Dart plugin in Google Play flavor
                        result.success(false)
                    }

                    "checkForUpdate" -> {
                        try {
                            val appUpdateManager = AppUpdateManagerFactory.create(activity.applicationContext)
                            appUpdateManager.appUpdateInfo
                                .addOnSuccessListener { info ->
                                    if (info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE &&
                                        info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE)
                                    ) {
                                        appUpdateManager.startUpdateFlow(
                                            info,
                                            activity,
                                            AppUpdateOptions.newBuilder(AppUpdateType.FLEXIBLE).build()
                                        )
                                        result.success(true)
                                    } else {
                                        result.success(false)
                                    }
                                }
                                .addOnFailureListener { result.success(false) }
                        } catch (_: Throwable) {
                            result.success(false)
                        }
                    }

                    "getInstallReferrer" -> {
                        try {
                            val client = InstallReferrerClient.newBuilder(activity.applicationContext).build()
                            client.startConnection(object : InstallReferrerStateListener {
                                override fun onInstallReferrerSetupFinished(responseCode: Int) {
                                    if (responseCode == InstallReferrerClient.InstallReferrerResponse.OK) {
                                        try {
                                            val ref = client.installReferrer?.installReferrer
                                            client.endConnection()
                                            result.success(ref)
                                        } catch (_: Throwable) {
                                            client.endConnection()
                                            result.success(null)
                                        }
                                    } else {
                                        client.endConnection()
                                        result.success(null)
                                    }
                                }

                                override fun onInstallReferrerServiceDisconnected() {
                                    result.success(null)
                                }
                            })
                        } catch (_: Throwable) {
                            result.success(null)
                        }
                    }

                    "getPushToken" -> result.success(null)

                    else -> result.notImplemented()
                }
            }
    }
}
