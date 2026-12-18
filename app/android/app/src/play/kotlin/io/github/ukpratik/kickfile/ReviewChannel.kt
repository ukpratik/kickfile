// SPDX-License-Identifier: GPL-3.0-or-later
package io.github.ukpratik.kickfile

import android.app.Activity
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import com.google.android.play.core.review.ReviewInfo
import com.google.android.play.core.review.ReviewManagerFactory
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Google Play build only (-PkickfilePlay=true): Play's in-app review dialog.
 * The GitHub/F-Droid build compiles src/foss/.../ReviewChannel.kt instead, with no Google code.
 *
 * Two steps, so Dart can check again in between that kickFile is still in front and idle:
 * "prepareReview" asks Play for a ReviewInfo (an IPC to the Play Store that can take a while),
 * "launchReview" shows the dialog with it. Play never says whether the user rated or whether a
 * dialog was shown. Every failure is silent.
 */
class ReviewChannel(private val activity: Activity, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "kickfile/review").also { it.setMethodCallHandler(this) }
    private val manager by lazy { ReviewManagerFactory.create(activity) }
    private var info: ReviewInfo? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(true)
            "prepareReview" -> prepare(result)
            "launchReview" -> launch(result)
            else -> result.notImplemented()
        }
    }

    private fun prepare(result: MethodChannel.Result) {
        info = null
        try {
            manager.requestReviewFlow().addOnCompleteListener { request ->
                info = if (request.isSuccessful) request.result else null
                result.success(info != null)
            }
        } catch (e: Exception) {
            result.success(false)
        }
    }

    private fun launch(result: MethodChannel.Result) {
        val ready = info
        info = null
        // Never over another app or a closing screen: only while this activity is in front.
        val resumed = (activity as? LifecycleOwner)?.lifecycle?.currentState?.isAtLeast(Lifecycle.State.RESUMED) == true
        if (ready == null || !resumed || activity.isFinishing || activity.isDestroyed) {
            result.success(false)
            return
        }
        try {
            manager.launchReviewFlow(activity, ready).addOnCompleteListener { result.success(true) }
        } catch (e: Exception) {
            result.success(false)
        }
    }

    fun dispose() = channel.setMethodCallHandler(null)
}
