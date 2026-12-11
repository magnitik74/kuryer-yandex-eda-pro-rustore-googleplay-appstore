package fast.courier.job

import android.app.Activity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import ru.rustore.sdk.appupdate.manager.factory.RuStoreAppUpdateManagerFactory
import ru.rustore.sdk.appupdate.model.AppUpdateOptions
import ru.rustore.sdk.appupdate.model.AppUpdateType
import ru.rustore.sdk.appupdate.model.UpdateAvailability
import ru.rustore.sdk.installreferrer.RuStoreInstallReferrerClient
import ru.rustore.sdk.review.RuStoreReviewManagerFactory

/**
 * RuStore-only native bridge (0 bytes of this file enter the Google Play flavor).
 */
object StoreBridgeHandler {
    private const val CHANNEL = "fast.courier.job/store_bridge"

    fun register(flutterEngine: FlutterEngine, activity: Activity) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestReview" -> {
                        try {
                            val manager = RuStoreReviewManagerFactory.create(activity.applicationContext)
                            manager.requestReviewFlow()
                                .addOnSuccessListener { reviewInfo ->
                                    manager.launchReviewFlow(reviewInfo)
                                        .addOnSuccessListener { result.success(true) }
                                        .addOnFailureListener { result.success(false) }
                                }
                                .addOnFailureListener { result.success(false) }
                        } catch (_: Throwable) {
                            result.success(false)
                        }
                    }

                    "checkForUpdate" -> {
                        try {
                            val updateManager = RuStoreAppUpdateManagerFactory.create(activity.applicationContext)
                            updateManager.getAppUpdateInfo()
                                .addOnSuccessListener { info ->
                                    if (info.updateAvailability == UpdateAvailability.UPDATE_AVAILABLE) {
                                        val options = AppUpdateOptions.Builder()
                                            .appUpdateType(AppUpdateType.FLEXIBLE)
                                            .build()
                                        updateManager.startUpdateFlow(info, options)
                                            .addOnSuccessListener { result.success(true) }
                                            .addOnFailureListener { result.success(false) }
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
                            val client = RuStoreInstallReferrerClient.create(activity.applicationContext)
                            client.getInstallReferrer()
                                .addOnSuccessListener { ref ->
                                    result.success(ref?.referrerId)
                                }
                                .addOnFailureListener { result.success(null) }
                        } catch (_: Throwable) {
                            result.success(null)
                        }
                    }

                    "getPushToken" -> {
                        // Populated once RuStore Push Project ID is configured in console.rustore.ru
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
