package com.docsparcels.docsparcels_app

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

// FlutterFragmentActivity: serve allo sblocco con impronta / riconoscimento del volto (local_auth)
class MainActivity : FlutterFragmentActivity() {
    private var misura: MisuraScatola? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Nota 643: misura della scatola con la fotocamera
        misura = MisuraScatola(this, flutterEngine)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        misura?.permesso(requestCode, grantResults)
    }
}
