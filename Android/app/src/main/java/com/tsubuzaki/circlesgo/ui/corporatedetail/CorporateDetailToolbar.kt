package com.tsubuzaki.circlesgo.ui.corporatedetail

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Link
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.StarBorder
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.api.catalog.WebCatalogColor
import com.tsubuzaki.circlesgo.database.tables.CorporateLink

@Composable
fun CorporateDetailToolbar(
    favoriteColor: WebCatalogColor?,
    links: List<CorporateLink>,
    onFavorite: () -> Unit,
    onOpenURL: (String) -> Unit
) {
    HorizontalDivider()
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(horizontal = 12.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        val tint = favoriteColor?.backgroundColor() ?: MaterialTheme.colorScheme.onSurfaceVariant
        TextButton(onClick = onFavorite) {
            Icon(
                imageVector = if (favoriteColor != null) Icons.Filled.Star else Icons.Filled.StarBorder,
                contentDescription = null,
                tint = tint,
                modifier = Modifier.size(20.dp)
            )
            Spacer(modifier = Modifier.width(6.dp))
            Text(
                text = stringResource(
                    if (favoriteColor != null) R.string.edit_favorite else R.string.add_to_favorites
                ),
                style = MaterialTheme.typography.labelLarge,
                color = tint
            )
        }
        Spacer(modifier = Modifier.weight(1f))
        val urls = links.mapNotNull { it.linkURL }
        if (urls.size == 1) {
            IconButton(onClick = { onOpenURL(urls.first()) }) {
                Icon(
                    imageVector = Icons.Filled.Link,
                    contentDescription = stringResource(R.string.links),
                    tint = MaterialTheme.colorScheme.primary
                )
            }
        } else if (urls.size > 1) {
            var isExpanded by remember { mutableStateOf(false) }
            Box {
                IconButton(onClick = { isExpanded = true }) {
                    Icon(
                        imageVector = Icons.Filled.Link,
                        contentDescription = stringResource(R.string.links),
                        tint = MaterialTheme.colorScheme.primary
                    )
                }
                DropdownMenu(expanded = isExpanded, onDismissRequest = { isExpanded = false }) {
                    urls.forEach { url ->
                        DropdownMenuItem(
                            text = { Text(url) },
                            onClick = {
                                isExpanded = false
                                onOpenURL(url)
                            }
                        )
                    }
                }
            }
        }
    }
}
