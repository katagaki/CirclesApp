package com.tsubuzaki.circlesgo.ui.login

import androidx.browser.customtabs.CustomTabColorSchemeParams
import androidx.browser.customtabs.CustomTabsIntent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.core.net.toUri
import com.tsubuzaki.circlesgo.R
import com.tsubuzaki.circlesgo.ui.buys.BuysOnboardingIcon
import com.tsubuzaki.circlesgo.ui.buys.BuysOnboardingIconKind
import com.tsubuzaki.circlesgo.ui.route.RouteOnboardingHero
import com.tsubuzaki.circlesgo.ui.route.RouteOnboardingIcon
import com.tsubuzaki.circlesgo.ui.route.RouteOnboardingIconKind
import com.tsubuzaki.circlesgo.ui.shared.OnboardingRow

@Composable
fun LoginView(
    authURL: () -> String,
    onLoginTapped: () -> Unit = {},
    onGuestTapped: () -> Unit = {}
) {
    val context = LocalContext.current
    val primaryColor = MaterialTheme.colorScheme.primary.toArgb()

    Column(
        modifier = Modifier.fillMaxSize().navigationBarsPadding(),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Column(
            modifier = Modifier.weight(1f).verticalScroll(rememberScrollState()),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Box(
                modifier = Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surfaceContainer)
                    .statusBarsPadding().padding(vertical = 16.dp),
                contentAlignment = Alignment.Center
            ) {
                RouteOnboardingHero(Modifier.widthIn(max = 220.dp))
            }
            Column(
                modifier = Modifier.widthIn(max = 540.dp).fillMaxWidth().padding(24.dp),
                verticalArrangement = Arrangement.spacedBy(18.dp)
            ) {
                Text(
                    text = stringResource(R.string.login_title),
                    style = MaterialTheme.typography.headlineLarge,
                    fontWeight = FontWeight.Bold
                )
                OnboardingRow(
                    stringResource(R.string.login_hero_catalog_title),
                    stringResource(R.string.login_hero_catalog_description)
                ) { LoginCatalogIcon() }
                OnboardingRow(
                    stringResource(R.string.login_hero_favorites_title),
                    stringResource(R.string.login_hero_favorites_description)
                ) { LoginFavoritesIcon() }
                OnboardingRow(
                    stringResource(R.string.route_onboarding_title),
                    stringResource(R.string.login_hero_guide_description)
                ) { RouteOnboardingIcon(RouteOnboardingIconKind.MODES) }
                OnboardingRow(
                    stringResource(R.string.login_hero_buys_title),
                    stringResource(R.string.login_hero_buys_description)
                ) { BuysOnboardingIcon(BuysOnboardingIconKind.SHARE) }
            }
        }
        Column(
            modifier = Modifier.widthIn(max = 540.dp).fillMaxWidth().padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Text(
                text = stringResource(R.string.login_sign_in_prompt),
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth()
            )
            Button(
                onClick = {
                    onLoginTapped()
                    val colorSchemeParams = CustomTabColorSchemeParams.Builder()
                        .setToolbarColor(primaryColor)
                        .build()

                    val customTabsIntent = CustomTabsIntent.Builder()
                        .setDefaultColorSchemeParams(colorSchemeParams)
                        .build()
                    customTabsIntent.launchUrl(context, authURL().toUri())
                },
                modifier = Modifier
                    .fillMaxWidth()
                    .height(52.dp),
                shape = RoundedCornerShape(26.dp)
            ) {
                Text(
                    text = stringResource(R.string.login_sign_in),
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold
                )
            }

            OutlinedButton(
                onClick = onGuestTapped,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(52.dp),
                shape = RoundedCornerShape(26.dp)
            ) {
                Text(
                    text = stringResource(R.string.login_guest_mode),
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.Bold
                )
            }
        }
    }
}
