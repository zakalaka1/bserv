import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// The `tel:` URI that hands a stored phone number to the system dialer.
///
/// The app stores North American numbers as `999-999-9999`, while the dialer
/// wants the bare digits, so the formatting characters are dropped. A value
/// with no digits at all has nothing to dial and yields null, which lets the
/// caller keep showing it as plain text.
Uri? phoneDialUri(String phone) {
  final digits = phone.replaceAll(RegExp('[^0-9]'), '');
  if (digits.isEmpty) {
    return null;
  }
  return Uri.parse('tel:$digits');
}

/// Replaces the platform launch in tests, which have no dialer to open. A
/// production build leaves it null and the real dialer is used.
@visibleForTesting
Future<bool> Function(Uri uri)? debugPhoneLauncherOverride;

/// Opens [uri] in the system dialer, or returns false when this platform
/// cannot dial (desktop web, for example) so the caller can offer a copy.
Future<bool> dialPhoneNumber(Uri uri) async {
  final override = debugPhoneLauncherOverride;
  if (override != null) {
    return override(uri);
  }
  if (!await canLaunchUrl(uri)) {
    return false;
  }
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
