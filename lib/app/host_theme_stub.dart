// Non-web stub: only the web build is embedded in the marketing site's booking
// shell, so native platforms never receive a host theme.

/// Removes the listener installed by [listenForHostTheme].
typedef HostThemeUnsubscribe = void Function();

/// No-op on non-web platforms.
HostThemeUnsubscribe listenForHostTheme(void Function(bool isDark) onTheme) {
  return () {};
}
