package com.tsubuzaki.circlesgo.ui.buys

import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.tsubuzaki.circlesgo.R

private const val MAX_ZOOM = 5f
private const val DOUBLE_TAP_ZOOM = 2.5f

@Composable
fun BuyPhotoViewer(photo: ByteArray, name: String, onDismiss: () -> Unit) {
    val bitmap = remember(photo) {
        BitmapFactory.decodeByteArray(photo, 0, photo.size)?.asImageBitmap()
    }
    var zoom by remember { mutableFloatStateOf(1f) }
    var offset by remember { mutableStateOf(Offset.Zero) }

    fun move(targetZoom: Float, targetOffset: Offset, size: IntSize) {
        zoom = targetZoom.coerceIn(1f, MAX_ZOOM)
        val limitX = size.width * (zoom - 1f) / 2f
        val limitY = size.height * (zoom - 1f) / 2f
        offset = Offset(
            targetOffset.x.coerceIn(-limitX, limitX),
            targetOffset.y.coerceIn(-limitY, limitY)
        )
    }

    fun zoomAround(point: Offset, pan: Offset, targetZoom: Float, size: IntSize) {
        val fromCenter = point - Offset(size.width / 2f, size.height / 2f)
        val ratio = targetZoom.coerceIn(1f, MAX_ZOOM) / zoom
        move(targetZoom, fromCenter - (fromCenter - offset) * ratio + pan, size)
    }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(Color.Black)
                .pointerInput(Unit) {
                    detectTransformGestures { centroid, pan, change, _ ->
                        zoomAround(centroid, pan, zoom * change, size)
                    }
                }
                .pointerInput(Unit) {
                    detectTapGestures(onDoubleTap = { point ->
                        zoomAround(point, Offset.Zero, if (zoom > 1f) 1f else DOUBLE_TAP_ZOOM, size)
                    })
                }
        ) {
            if (bitmap != null) {
                Image(
                    bitmap = bitmap,
                    contentDescription = name,
                    contentScale = ContentScale.Fit,
                    modifier = Modifier
                        .fillMaxSize()
                        .graphicsLayer {
                            scaleX = zoom
                            scaleY = zoom
                            translationX = offset.x
                            translationY = offset.y
                        }
                )
            }
            IconButton(
                onClick = onDismiss,
                modifier = Modifier.align(Alignment.TopEnd).safeDrawingPadding().padding(8.dp)
            ) {
                Icon(Icons.Filled.Close, stringResource(R.string.close), tint = Color.White)
            }
        }
    }
}
