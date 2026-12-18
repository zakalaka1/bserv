import 'package:flutter/material.dart';

import '../../app/app_config.dart';
import '../../l10n/app_localizations.dart';
import '../../services/url_launcher_service.dart';

/// Tells phone visitors of the web build to use the mobile app instead.
///
/// The page-level check in `web/index.html` catches most phones before Flutter
/// loads; this screen is the in-app fallback for narrow windows and anything
/// the page-level check lets through. [onContinueOnWeb] lets a visitor skip the
/// app and use the web version anyway.
class DownloadAppScreen extends StatelessWidget {
  const DownloadAppScreen({super.key, required this.onContinueOnWeb});

  /// Called when the visitor chooses the web version over the mobile app.
  final VoidCallback onContinueOnWeb;

  Future<void> _open(BuildContext context, String url) async {
    final opened = await launchWebsite(Uri.parse(url));
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.downloadAppUnavailable),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Image.asset(
                      isDark
                          ? 'assets/images/logo_dark3.png'
                          : 'assets/images/logo_light3.png',
                      key: const ValueKey('download-app-logo'),
                      height: 56,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    l10n.downloadAppTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.downloadAppBody,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 32),
                  if (AppDownload.playStoreUrl.isNotEmpty)
                    FilledButton.icon(
                      onPressed: () => _open(context, AppDownload.playStoreUrl),
                      icon: const Icon(Icons.android),
                      label: Text(l10n.downloadAppAndroid),
                    ),
                  if (AppDownload.appStoreUrl.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => _open(context, AppDownload.appStoreUrl),
                      icon: const Icon(Icons.apple),
                      label: Text(l10n.downloadAppIos),
                    ),
                  ],
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: onContinueOnWeb,
                    child: Text(l10n.downloadAppContinueOnWeb),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
