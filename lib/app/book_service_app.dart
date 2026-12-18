import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../data/appointments/appointment_repository.dart';
import '../data/blocked_phones/blocked_phone_repository.dart';
import '../data/content/business_content_repository.dart';
import '../data/content/work_notes_repository.dart';
import '../data/maintenance/maintenance_reminder_repository.dart';
import '../data/todo/todo_repository.dart';
import '../data/user/user_settings_repository.dart';
import '../l10n/app_localizations.dart';
import '../services/auth_gateway.dart';
import 'book_service_shell.dart';
import 'host_theme_stub.dart'
    if (dart.library.js_interop) 'host_theme_web.dart'
    as host_theme;
import 'web_mobile_gate.dart';

/// The Material 3 seed colour: a natural-gas flame blue that tints the
/// whole app's accent palette in both light and dark mode.
const _gasBlueSeed = Color(0xFF1A73E8);

class BookServiceApp extends StatefulWidget {
  const BookServiceApp({
    super.key,
    required this.authGateway,
    required this.appointmentRepository,
    required this.blockedPhoneRepository,
    required this.businessContentRepository,
    required this.workNotesRepository,
    required this.maintenanceRepository,
    required this.todoRepository,
    required this.userSettingsRepository,
  });

  final AuthGateway authGateway;
  final AppointmentRepository appointmentRepository;
  final BlockedPhoneRepository blockedPhoneRepository;
  final BusinessContentRepository businessContentRepository;
  final WorkNotesRepository workNotesRepository;
  final MaintenanceReminderRepository maintenanceRepository;
  final TodoRepository todoRepository;
  final UserSettingsRepository userSettingsRepository;

  @override
  State<BookServiceApp> createState() => _BookServiceAppState();
}

class _BookServiceAppState extends State<BookServiceApp> {
  ThemeMode _themeMode = UserSettings.defaults.themeMode;
  bool _isLeftHanded = UserSettings.defaults.isLeftHanded;
  AuthState _authState = const AuthState.signedOut();
  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<UserSettings>? _settingsSubscription;
  // The account the settings subscription belongs to; null while signed out.
  String? _settingsUserId;
  // Removes the host-theme listener installed when the web shell embeds the app.
  host_theme.HostThemeUnsubscribe? _hostThemeUnsubscribe;

  @override
  void initState() {
    super.initState();
    _authState = widget.authGateway.currentState;
    _watchUserSettings(_authState.userId);
    _authSubscription = widget.authGateway.authStateChanges.listen((value) {
      if (!mounted) {
        return;
      }
      setState(() {
        _authState = value;
        // Adopting the new account's layout happens before the frame builds,
        // so one user's theme never flashes inside another user's session.
        _watchUserSettings(value.userId);
      });
    });

    // When the app is embedded in the marketing site's booking shell, the
    // surrounding page owns the light/dark toggle; follow it. No-op natively.
    _hostThemeUnsubscribe = host_theme.listenForHostTheme((isDark) {
      final next = isDark ? ThemeMode.dark : ThemeMode.light;
      if (!mounted || _themeMode == next) {
        return;
      }
      setState(() => _themeMode = next);
    });
  }

  @override
  void dispose() {
    _hostThemeUnsubscribe?.call();
    _authSubscription?.cancel();
    _settingsSubscription?.cancel();
    super.dispose();
  }

  /// Follows the signed-in account's saved layout. Signed-out visitors get the
  /// defaults for the session and nothing is written for them.
  void _watchUserSettings(String? userId) {
    if (userId == _settingsUserId) {
      return;
    }
    _settingsUserId = userId;
    _settingsSubscription?.cancel();
    _settingsSubscription = null;

    // Start from the defaults until the account's settings arrive; a new
    // account has no document yet, so it stays right-handed in system mode.
    _themeMode = UserSettings.defaults.themeMode;
    _isLeftHanded = UserSettings.defaults.isLeftHanded;
    if (userId == null) {
      return;
    }

    _settingsSubscription = widget.userSettingsRepository
        .watchUserSettings(userId: userId)
        .listen((settings) {
          if (!mounted) {
            return;
          }
          setState(() {
            _themeMode = settings.themeMode;
            _isLeftHanded = settings.isLeftHanded;
          });
        });
  }

  void _toggleTheme(bool isCurrentlyDark) {
    setState(() {
      _themeMode = isCurrentlyDark ? ThemeMode.light : ThemeMode.dark;
    });
    _saveUserSettings();
  }

  void _toggleHandedness() {
    setState(() => _isLeftHanded = !_isLeftHanded);
    _saveUserSettings();
  }

  /// Writes the current layout to the signed-in account. Signed-out visitors
  /// keep it for the session only.
  void _saveUserSettings() {
    final userId = _settingsUserId;
    if (userId == null) {
      return;
    }
    unawaited(_writeUserSettings(userId));
  }

  Future<void> _writeUserSettings(String userId) async {
    try {
      await widget.userSettingsRepository.saveUserSettings(
        userId: userId,
        settings: UserSettings(
          isLeftHanded: _isLeftHanded,
          themeMode: _themeMode,
        ),
      );
    } catch (_) {
      // A failed write only costs the preference on the next launch; the
      // session already shows the new value and must not break on it.
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _gasBlueSeed),
        useMaterial3: true,
      ),
      themeMode: _themeMode,
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _gasBlueSeed,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      // Phones that reach the web build get the "download the app" page
      // instead of the full app; desktop screens see the app itself.
      home: WebMobileGate(
        child: BookServiceShell(
          isAdminLoggedIn: _authState.isAdmin,
          isAuthenticated: _authState.isAuthenticated,
          authGateway: widget.authGateway,
          appointmentRepository: widget.appointmentRepository,
          blockedPhoneRepository: widget.blockedPhoneRepository,
          businessContentRepository: widget.businessContentRepository,
          workNotesRepository: widget.workNotesRepository,
          maintenanceRepository: widget.maintenanceRepository,
          todoRepository: widget.todoRepository,
          isLeftHanded: _isLeftHanded,
          onToggleHandedness: _toggleHandedness,
          onToggleTheme: _toggleTheme,
        ),
      ),
    );
  }
}
