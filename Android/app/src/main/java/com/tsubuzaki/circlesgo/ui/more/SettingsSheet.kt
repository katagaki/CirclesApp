package com.tsubuzaki.circlesgo.ui.more

import androidx.browser.customtabs.CustomTabColorSchemeParams
import androidx.browser.customtabs.CustomTabsIntent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.Login
import androidx.compose.material.icons.automirrored.outlined.Logout
import androidx.compose.material.icons.automirrored.outlined.MenuBook
import androidx.compose.material.icons.automirrored.outlined.OpenInNew
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.outlined.CalendarToday
import androidx.compose.material.icons.outlined.ChevronRight
import androidx.compose.material.icons.outlined.CloudDownload
import androidx.compose.material.icons.outlined.Code
import androidx.compose.material.icons.outlined.DarkMode
import androidx.compose.material.icons.outlined.Hd
import androidx.compose.material.icons.outlined.Image
import androidx.compose.material.icons.outlined.Language
import androidx.compose.material.icons.outlined.Layers
import androidx.compose.material.icons.outlined.Map
import androidx.compose.material.icons.outlined.Tag
import androidx.compose.material.icons.outlined.VisibilityOff
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.core.net.toUri
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.state.Unifier
import com.tsubuzaki.circlesgo.state.UserSelections
import com.tsubuzaki.circlesgo.ui.shared.LocalAuthenticator
import com.tsubuzaki.circlesgo.ui.shared.LocalDemoMode
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsSheet(
    unifier: Unifier,
    selections: UserSelections,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val primaryColor = MaterialTheme.colorScheme.primary.toArgb()
    val showGenreOverlay by selections.showGenreOverlay.collectAsState()
    val darkenMapInDarkMode by selections.darkenMapInDarkMode.collectAsState()
    val useHighResolutionMaps by selections.useHighResolutionMaps.collectAsState()
    val showWebCuts by selections.showWebCuts.collectAsState()
    val showSpaceName by selections.showSpaceName.collectAsState()
    val showDay by selections.showDay.collectAsState()
    val isPrivacyMode by selections.isPrivacyMode.collectAsState()
    val isDemoMode = LocalDemoMode.current
    val authenticator = LocalAuthenticator.current
    val isUsingWithoutAccount by authenticator.isUsingWithoutAccount.collectAsState()
    val isJapanese = LocalConfiguration.current.locales[0].language == Locale.JAPANESE.language

    fun openUrl(url: String) {
        onDismiss()
        val colorSchemeParams = CustomTabColorSchemeParams.Builder()
            .setToolbarColor(primaryColor)
            .build()
        CustomTabsIntent.Builder()
            .setDefaultColorSchemeParams(colorSchemeParams)
            .build()
            .launchUrl(context, url.toUri())
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 24.dp, end = 12.dp, bottom = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = stringResource(R.string.settings),
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.weight(1f)
                )
                IconButton(onClick = onDismiss) {
                    Icon(
                        imageVector = Icons.Default.Close,
                        contentDescription = stringResource(R.string.close)
                    )
                }
            }

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 16.dp)
                    .padding(top = 4.dp, bottom = 24.dp),
                verticalArrangement = Arrangement.spacedBy(20.dp)
            ) {
                if (isUsingWithoutAccount) {
                    SettingsSectionCard(title = stringResource(R.string.settings_section_account)) {
                        SettingsActionRow(
                            title = stringResource(R.string.login_sign_in),
                            icon = Icons.AutoMirrored.Outlined.Login,
                            tint = MaterialTheme.colorScheme.primary,
                            onClick = {
                                onDismiss()
                                authenticator.exitWithoutAccount()
                            }
                        )
                    }
                } else {
                    SettingsSectionCard(title = stringResource(R.string.settings_section_data)) {
                        SettingsActionRow(
                            title = stringResource(R.string.manage_event_data),
                            icon = Icons.Outlined.CloudDownload,
                            trailingIcon = Icons.Outlined.ChevronRight,
                            onClick = {
                                onDismiss()
                                unifier.setIsEventDataPresenting(true)
                            }
                        )
                    }
                }

                SettingsSectionCard(title = stringResource(R.string.settings_section_map_appearance)) {
                    SettingsToggleRow(
                        title = stringResource(R.string.show_genre_overlay),
                        icon = Icons.Outlined.Layers,
                        checked = showGenreOverlay,
                        onCheckedChange = { selections.setShowGenreOverlay(it) }
                    )
                    SettingsRowDivider()
                    SettingsToggleRow(
                        title = stringResource(R.string.darken_map_in_dark_mode),
                        icon = Icons.Outlined.DarkMode,
                        checked = darkenMapInDarkMode,
                        onCheckedChange = { selections.setDarkenMapInDarkMode(it) }
                    )
                    SettingsRowDivider()
                    SettingsToggleRow(
                        title = stringResource(R.string.use_high_resolution_maps),
                        icon = Icons.Outlined.Hd,
                        checked = useHighResolutionMaps,
                        onCheckedChange = { selections.setUseHighResolutionMaps(it) }
                    )
                }

                SettingsSectionCard(title = stringResource(R.string.settings_section_circle_appearance)) {
                    SettingsToggleRow(
                        title = stringResource(R.string.show_web_cuts),
                        icon = Icons.Outlined.Image,
                        checked = showWebCuts,
                        onCheckedChange = { selections.setShowWebCuts(it) }
                    )
                    SettingsRowDivider()
                    SettingsToggleRow(
                        title = stringResource(R.string.show_space_name),
                        icon = Icons.Outlined.Tag,
                        checked = showSpaceName,
                        onCheckedChange = { selections.setShowSpaceName(it) }
                    )
                    SettingsRowDivider()
                    SettingsToggleRow(
                        title = stringResource(R.string.show_day),
                        icon = Icons.Outlined.CalendarToday,
                        checked = showDay,
                        onCheckedChange = { selections.setShowDay(it) }
                    )
                }

                SettingsSectionCard(title = stringResource(R.string.settings_section_modes)) {
                    SettingsToggleRow(
                        title = stringResource(R.string.privacy_mode),
                        icon = Icons.Outlined.VisibilityOff,
                        checked = isPrivacyMode,
                        onCheckedChange = { selections.setIsPrivacyMode(it) }
                    )
                }

                if (!isUsingWithoutAccount) {
                    SettingsSectionCard(title = stringResource(R.string.settings_section_useful_resources)) {
                        SettingsActionRow(
                            title = stringResource(R.string.link_web_catalog),
                            icon = Icons.AutoMirrored.Outlined.MenuBook,
                            trailingIcon = Icons.AutoMirrored.Outlined.OpenInNew,
                            onClick = {
                                openUrl(
                                    if (isJapanese) "https://webcatalog.circle.ms"
                                    else "https://int.webcatalog.circle.ms/en/catalog"
                                )
                            }
                        )
                        SettingsRowDivider()
                        SettingsActionRow(
                            title = stringResource(R.string.link_official_site),
                            icon = Icons.Outlined.Language,
                            trailingIcon = Icons.AutoMirrored.Outlined.OpenInNew,
                            onClick = { openUrl("https://comiket.co.jp") }
                        )
                        SettingsRowDivider()
                        SettingsActionRow(
                            title = stringResource(R.string.link_floor_map),
                            icon = Icons.Outlined.Map,
                            trailingIcon = Icons.AutoMirrored.Outlined.OpenInNew,
                            onClick = {
                                openUrl(
                                    if (isJapanese) "https://www.bigsight.jp/visitor/floormap/"
                                    else "https://www.bigsight.jp/english/visitor/floormap/"
                                )
                            }
                        )
                    }
                }

                SettingsSectionCard(title = stringResource(R.string.settings_section_about)) {
                    SettingsActionRow(
                        title = stringResource(R.string.link_source_code),
                        icon = Icons.Outlined.Code,
                        trailingIcon = Icons.AutoMirrored.Outlined.OpenInNew,
                        onClick = { openUrl("https://github.com/katagaki/CirclesApp") }
                    )
                    if (!isUsingWithoutAccount) {
                        SettingsRowDivider()
                        SettingsActionRow(
                            title = stringResource(
                                if (isDemoMode) R.string.exit_demo_mode else R.string.sign_out
                            ),
                            icon = Icons.AutoMirrored.Outlined.Logout,
                            tint = MaterialTheme.colorScheme.error,
                            onClick = {
                                onDismiss()
                                unifier.setIsGoingToSignOut(true)
                            }
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun SettingsRowDivider() {
    HorizontalDivider(
        modifier = Modifier.padding(horizontal = 16.dp),
        color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.5f)
    )
}
