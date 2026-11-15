import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Replaces the platform launch in tests, which have no browser to open. A
/// production build leaves it null and the real browser is used.
@visibleForTesting
Future<bool> Function(Uri uri)? debugUrlLauncherOverride;

/// Opens [uri] in the system browser, or returns false when this platform
/// cannot open it.
Future<bool> launchWebsite(Uri uri) async {
  final override = debugUrlLauncherOverride;
  if (override != null) {
    return override(uri);
  }
  if (!await canLaunchUrl(uri)) {
    return false;
  }
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
