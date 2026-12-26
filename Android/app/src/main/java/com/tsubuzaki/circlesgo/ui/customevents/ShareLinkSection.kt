package com.tsubuzaki.circlesgo.ui.customevents

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.Link
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.customevents.CustomEvent
import com.tsubuzaki.circlesgo.customevents.sharing.EventSharing
import kotlinx.coroutines.launch

@Composable
fun ShareLinkSection(event: CustomEvent, sharing: EventSharing, includesCircles: Boolean) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val url = sharing.linkURL(event)

    ShareSectionCard(title = stringResource(R.string.custom_events_share_link_title)) {
        if (url != null) {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedButton(
                    onClick = {
                        val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                        clipboard.setPrimaryClip(ClipData.newPlainText(event.name, url))
                        sharing.reportCopied()
                    },
                    enabled = !sharing.isBusy,
                    modifier = Modifier.weight(1f)
                ) {
                    Icon(Icons.Outlined.ContentCopy, contentDescription = null, modifier = Modifier.size(16.dp))
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(stringResource(R.string.custom_events_share_copy_link))
                }
                OutlinedButton(
                    onClick = { scope.launch { sharing.uploadLink(includesCircles) } },
                    enabled = !sharing.isBusy,
                    modifier = Modifier.weight(1f)
                ) {
                    Text(stringResource(R.string.custom_events_share_update_link))
                }
            }
            RemoveSharedCopyButton(
                label = stringResource(R.string.custom_events_share_remove_link),
                enabled = !sharing.isBusy,
                onClick = { scope.launch { sharing.removeLink() } }
            )
        } else {
            OutlinedButton(
                onClick = { scope.launch { sharing.uploadLink(includesCircles) } },
                enabled = !sharing.isBusy,
                shape = RoundedCornerShape(24.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                Icon(Icons.Outlined.Link, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(modifier = Modifier.width(8.dp))
                Text(stringResource(R.string.custom_events_share_create_link))
            }
        }
    }
}
