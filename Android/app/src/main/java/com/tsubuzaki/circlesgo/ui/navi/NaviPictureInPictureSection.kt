package com.tsubuzaki.circlesgo.ui.navi

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.PictureInPictureAlt
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.state.Navigator
import com.tsubuzaki.circlesgo.ui.more.SettingsToggleRow

@Composable
fun NaviPictureInPictureSection(navigator: Navigator) {
    Column(modifier = Modifier.fillMaxWidth()) {
        Surface(
            shape = RoundedCornerShape(20.dp),
            color = MaterialTheme.colorScheme.surfaceContainerHigh
        ) {
            SettingsToggleRow(
                title = stringResource(R.string.navi_picture_in_picture),
                icon = Icons.Filled.PictureInPictureAlt,
                checked = navigator.showsPictureInPicture,
                onCheckedChange = { navigator.changeShowsPictureInPicture(it) }
            )
        }
        Text(
            stringResource(R.string.navi_picture_in_picture_footer),
            style = MaterialTheme.typography.bodySmall,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)
        )
    }
}
