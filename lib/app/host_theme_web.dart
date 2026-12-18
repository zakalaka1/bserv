// Web-only bridge to the booking shell that embeds this app.
//
// `booking/index.html` in the marketing site keeps the site's header and footer
// around the app and owns the light/dark toggle. The app runs in an iframe and
// cannot read that toggle, so the shell posts the chosen theme here and the app
// applies it. The app also asks for the current theme on start because Flutter
// boots after the iframe's load event, when the shell's first post may be gone.

import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Removes the listener installed by [listenForHostTheme].
typedef HostThemeUnsubscribe = void Function();

const _themeMessage = 'gtagas-theme';
const _requestMessage = 'gtagas-theme-request';

/// Calls [onTheme] whenever the embedding page changes its light/dark theme.
HostThemeUnsubscribe listenForHostTheme(void Function(bool isDark) onTheme) {
  void handleMessage(web.Event event) {
    final message = event as web.MessageEvent;
    // Only trust messages from the page that framed us.
    if (message.origin != web.window.location.origin) {
      return;
    }
    final data = message.data.dartify();
    if (data is! Map || data['type'] != _themeMessage) {
      return;
    }
    onTheme(data['theme'] == 'dark');
  }

  final listener = handleMessage.toJS;
  web.window.addEventListener('message', listener);

  web.window.parent?.postMessage(
    {'type': _requestMessage}.jsify(),
    web.window.location.origin.toJS,
  );

  return () => web.window.removeEventListener('message', listener);
}
