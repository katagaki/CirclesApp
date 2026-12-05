package com.tsubuzaki.circlesgo.ui.shared

import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.res.stringResource
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.state.DataManager
import kotlinx.coroutines.launch

@Composable
fun DataUpdateFailedDialog(dataManager: DataManager) {
    val isFailed by dataManager.isDataUpdateFailed.collectAsState()
    val scope = rememberCoroutineScope()

    if (isFailed) {
        AlertDialog(
            onDismissRequest = { dataManager.dismissDataUpdateFailure() },
            title = { Text(stringResource(R.string.download_failed_title)) },
            text = { Text(stringResource(R.string.download_failed_message)) },
            confirmButton = {
                TextButton(onClick = {
                    dataManager.dismissDataUpdateFailure()
                    scope.launch { dataManager.updateData() }
                }) {
                    Text(stringResource(R.string.retry))
                }
            },
            dismissButton = {
                TextButton(onClick = { dataManager.dismissDataUpdateFailure() }) {
                    Text(stringResource(R.string.cancel))
                }
            }
        )
    }
}
