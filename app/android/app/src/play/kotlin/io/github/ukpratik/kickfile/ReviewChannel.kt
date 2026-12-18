// SPDX-License-Identifier: GPL-3.0-or-later
package io.github.ukpratik.kickfile

import android.app.Activity
import com.google.android.play.core.review.ReviewManagerFactory
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Google Play build only (-PkickfilePlay=true): Play's in-app review dialog.
 * The GitHub/F-Droid build compiles src/foss/.../ReviewChannel.kt instead, with no Google code.
 *
 * Play never says whether the user rated or whether a dialog was shown, so "requestReview"
 * only reports that the flow ran. Every failure is silent.
 */
class ReviewChannel(private val activity: Activity, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "kickfile/review").also { it.setMethodCallHandler(this) }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(true)
            "requestReview" -> requestReview(result)
            else -> result.notImplemented()
        }
    }

    private fun requestReview(result: MethodChannel.Result) {
        try {
            val manager = ReviewManagerFactory.create(activity)
            manager.requestReviewFlow().addOnCompleteListener { request ->
                if (!request.isSuccessful || activity.isFinishing || activity.isDestroyed) {
                    result.success(false)
                    return@addOnCompleteListener
                }
                manager.launchReviewFlow(activity, request.result).addOnCompleteListener { result.success(true) }
            }
        } catch (e: Exception) {
            result.success(false)
        }
    }

    fun dispose() = channel.setMethodCallHandler(null)
}
