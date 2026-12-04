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
fun CorporateDownloadDialog(dataManager: DataManager) {
    val isPromptShowing by dataManager.isCorporateDownloadPromptShowing.collectAsState()
    val isFailed by dataManager.isCorporateDownloadFailed.collectAsState()
    val scope = rememberCoroutineScope()

    if (isPromptShowing) {
        AlertDialog(
            onDismissRequest = { dataManager.dismissCorporateDownloadPrompt() },
            title = { Text(stringResource(R.string.corporate_download_title)) },
            text = { Text(stringResource(R.string.corporate_download_message)) },
            confirmButton = {
                TextButton(onClick = {
                    scope.launch { dataManager.confirmCorporateDownload() }
                }) {
                    Text(stringResource(R.string.download_action))
                }
            },
            dismissButton = {
                TextButton(onClick = { dataManager.dismissCorporateDownloadPrompt() }) {
                    Text(stringResource(R.string.not_now))
                }
            }
        )
    }

    if (isFailed) {
        AlertDialog(
            onDismissRequest = { dataManager.dismissCorporateDownloadFailure() },
            title = { Text(stringResource(R.string.download_failed_title)) },
            text = { Text(stringResource(R.string.download_failed_message)) },
            confirmButton = {
                TextButton(onClick = {
                    scope.launch { dataManager.confirmCorporateDownload() }
                }) {
                    Text(stringResource(R.string.retry))
                }
            },
            dismissButton = {
                TextButton(onClick = { dataManager.dismissCorporateDownloadFailure() }) {
                    Text(stringResource(R.string.cancel))
                }
            }
        )
    }
}
