package com.tsubuzaki.circlesgo.ui.unified

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material3.ExperimentalMaterial3ExpressiveApi
import androidx.compose.material3.FloatingToolbarDefaults
import androidx.compose.material3.HorizontalFloatingToolbar
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.database.CatalogDatabase
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.ui.shared.LocalAuthenticator

@OptIn(ExperimentalMaterial3ExpressiveApi::class)
@Composable
fun UnifiedTopBar(
    database: CatalogDatabase,
    selections: UserSelections,
    onSettingsClick: () -> Unit,
    onImportMapClick: () -> Unit = {},
    onImportPackageClick: () -> Unit = {},
    onShareEventClick: (eventId: String) -> Unit = {},
    onBrowseGalleryClick: () -> Unit = {},
    onEditMapClick: (eventId: String, mapId: Int) -> Unit = { _, _ -> },
    modifier: Modifier = Modifier
) {
    val authenticator = LocalAuthenticator.current
    val isUsingWithoutAccount by authenticator.isUsingWithoutAccount.collectAsState()
    val selectedDate by selections.date.collectAsState()
    val selectedMap by selections.map.collectAsState()
    val hasControl = isUsingWithoutAccount || (selectedDate != null && selectedMap != null)

    Row(
        modifier = modifier
            .fillMaxWidth()
            .statusBarsPadding()
            .padding(horizontal = 16.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically
    ) {
        if (hasControl) {
            Box(modifier = Modifier.weight(1f, fill = false)) {
                HorizontalFloatingToolbar(
                    colors = FloatingToolbarDefaults.vibrantFloatingToolbarColors(),
                    expanded = true,
                    content = {
                        UnifiedControl(
                            database = database,
                            selections = selections,
                            onImportMapClick = onImportMapClick,
                            onImportPackageClick = onImportPackageClick,
                            onShareEventClick = onShareEventClick,
                            onBrowseGalleryClick = onBrowseGalleryClick,
                            onEditMapClick = onEditMapClick
                        )
                    }
                )
            }
            Spacer(modifier = Modifier.width(12.dp))
        } else {
            Spacer(modifier = Modifier.width(1.dp))
        }

        HorizontalFloatingToolbar(
            colors = FloatingToolbarDefaults.vibrantFloatingToolbarColors(),
            expanded = true,
            content = {
                IconButton(onClick = onSettingsClick) {
                    Icon(
                        imageVector = Icons.Outlined.Settings,
                        contentDescription = stringResource(R.string.settings)
                    )
                }
            }
        )
    }
}
