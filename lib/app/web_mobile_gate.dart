import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../features/booking/download_app_screen.dart';

/// Swaps the full app for the "download the mobile app" screen on phone-sized
/// web viewports.
///
/// `web/index.html` already replaces the app with a static download page on
/// phones before Flutter loads; this widget is the in-app fallback for narrow
/// windows and for any phone the page-level check lets through. Native builds
/// and desktop-sized browsers always get [child].
class WebMobileGate extends StatefulWidget {
  const WebMobileGate({
    super.key,
    required this.child,
    this.breakpoint = 600,
    @visibleForTesting this.forceWeb,
  });

  /// The full app shown on desktop-sized web viewports.
  final Widget child;

  /// The shortest viewport side, in logical pixels, below which the download
  /// screen replaces the app. A phone in landscape is still narrower than this
  /// on its shortest side, so it is caught too.
  final double breakpoint;

  /// Overrides the web check in tests, which run on the VM where [kIsWeb] is
  /// always false. Production builds leave it null.
  final bool? forceWeb;

  @override
  State<WebMobileGate> createState() => _WebMobileGateState();
}

class _WebMobileGateState extends State<WebMobileGate> {
  /// Set once the visitor chooses to keep using the web version anyway.
  bool _continueOnWeb = false;

  @override
  Widget build(BuildContext context) {
    final isWeb = widget.forceWeb ?? kIsWeb;
    if (!isWeb) {
      return widget.child;
    }
    final isPhone = MediaQuery.sizeOf(context).shortestSide < widget.breakpoint;
    if (!isPhone || _continueOnWeb) {
      return widget.child;
    }
    return DownloadAppScreen(
      onContinueOnWeb: () => setState(() => _continueOnWeb = true),
    );
  }
}
