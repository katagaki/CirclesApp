package com.tsubuzaki.circlesgo.ui.navi.pip

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.unit.Constraints
import com.tsubuzaki.circlesgo.state.GuidePictureInPicture
import com.tsubuzaki.circlesgo.state.Navigator

/** Covers the app with the step being walked while it is shrunk to a floating window. */
@Composable
fun GuidePipHost(
    pictureInPicture: GuidePictureInPicture,
    navigator: Navigator,
    darkenInDarkMode: Boolean,
    content: @Composable () -> Unit
) {
    val isShowing = pictureInPicture.isShowing
    val fullSize = remember { arrayOfNulls<Constraints>(1) }

    LaunchedEffect(
        pictureInPicture.isEligible, navigator.stepIndex, navigator.route, navigator.isFinished, navigator.isTrapped
    ) {
        pictureInPicture.update()
    }

    Box(modifier = Modifier.fillMaxSize()) {
        Box(
            // Kept at full size, so the map and sheet come back where they were left.
            modifier = Modifier.layout { measurable, constraints ->
                if (!isShowing) fullSize[0] = constraints
                val placeable = measurable.measure(fullSize[0] ?: constraints)
                layout(constraints.maxWidth, constraints.maxHeight) { placeable.place(0, 0) }
            }
        ) {
            content()
        }
        if (isShowing) GuidePipView(navigator, darkenInDarkMode)
    }
}
