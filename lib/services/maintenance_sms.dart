import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// The `sms:` URI that opens the Messages app with [message] pre-filled for
/// [phone].
///
/// Android takes the body as the first query parameter (`?body=`), while iOS
/// expects it after an `&`. The app stores North American numbers as
/// `999-999-9999`, so the formatting characters are dropped. A value with no
/// digits yields null, which lets the caller explain that there is no number
/// to message.
Uri? maintenanceSmsUri({required String phone, required String message}) {
  final digits = phone.replaceAll(RegExp('[^0-9]'), '');
  if (digits.isEmpty) {
    return null;
  }
  final body = Uri.encodeComponent(message);
  final separator = defaultTargetPlatform == TargetPlatform.iOS ? '&' : '?';
  return Uri.parse('sms:$digits${separator}body=$body');
}

/// Replaces the platform launch in tests, which have no Messages app to open. A
/// production build leaves it null and the real app is used.
@visibleForTesting
Future<bool> Function(Uri uri)? debugSmsLauncherOverride;

/// Opens [uri] in the system Messages app, or returns false when this platform
/// cannot open it so the caller can explain why nothing happened.
Future<bool> openSmsApp(Uri uri) async {
  final override = debugSmsLauncherOverride;
  if (override != null) {
    return override(uri);
  }
  if (!await canLaunchUrl(uri)) {
    return false;
  }
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
