// SPDX-License-Identifier: GPL-3.0-or-later
package io.github.ukpratik.kickfile

import android.app.Activity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * GitHub and F-Droid build: no Google Play code. Reports "not available", so the app never
 * prompts for a rating and hides "Rate on Google Play". The Play build uses src/play instead.
 */
class ReviewChannel(@Suppress("UNUSED_PARAMETER") activity: Activity, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "kickfile/review").also { it.setMethodCallHandler(this) }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(false)
            "prepareReview", "launchReview" -> result.success(false)
            else -> result.notImplemented()
        }
    }

    fun dispose() = channel.setMethodCallHandler(null)
}
