// SPDX-License-Identifier: GPL-3.0-or-later
package io.github.ukpratik.kickfile

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var files: KfFiles? = null
    private var review: ReviewChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        files = KfFiles(this, flutterEngine.dartExecutor.binaryMessenger).also { it.handleIntent(intent) }
        // Play build: src/play (Google in-app review). Other builds: src/foss (no-op).
        review = ReviewChannel(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        files?.handleIntent(intent)
    }

    @Deprecated("Activity result API via FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (files?.onActivityResult(requestCode, resultCode, data) != true) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onDestroy() {
        files?.dispose()
        review?.dispose()
        super.onDestroy()
    }
}
