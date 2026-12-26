package com.tsubuzaki.circlesgo.sharedbuys

import android.content.Context
import androidx.core.net.toUri
import com.google.mlkit.common.sdkinternal.MlKitContext
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.codescanner.GmsBarcodeScannerOptions
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning

/** Play Services owns the camera, so no CAMERA permission is needed. */
object SharedBuysScanner {

    fun scan(
        context: Context,
        onJoin: (android.net.Uri) -> Unit,
        onError: (Exception) -> Unit = {}
    ) {
        MlKitContext.initializeIfNeeded(context.applicationContext)
        val options = GmsBarcodeScannerOptions.Builder()
            .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
            .enableAutoZoom()
            .build()
        GmsBarcodeScanning.getClient(context, options)
            .startScan()
            .addOnSuccessListener { barcode ->
                val raw = barcode.rawValue ?: return@addOnSuccessListener
                val uri = runCatching { raw.toUri() }.getOrNull()
                // Anything that is not a join link is somebody else's QR code. Whether
                // the key inside a link that does look right is usable is join()'s call
                // to make, not ours.
                if (uri?.scheme == "circles-app" && uri.host == SharedBuysSession.JOIN_HOST) {
                    onJoin(uri)
                }
            }
            .addOnFailureListener { error -> onError(error as? Exception ?: Exception(error)) }
    }
}
