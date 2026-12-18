import 'package:bserv/app/app_config.dart';
import 'package:bserv/app/web_mobile_gate.dart';
import 'package:bserv/features/booking/download_app_screen.dart';
import 'package:bserv/l10n/app_localizations.dart';
import 'package:bserv/services/url_launcher_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

const _fullAppKey = ValueKey('full-app');

Widget _fullApp() => const ColoredBox(key: _fullAppKey, color: Colors.blue);

Widget _host(Widget home) => MaterialApp(
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

/// Sets the test surface to [size] logical pixels.
void _setSurface(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

void main() {
  testWidgets('native builds always show the full app', (tester) async {
    _setSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      _host(WebMobileGate(forceWeb: false, child: _fullApp())),
    );

    expect(find.byKey(_fullAppKey), findsOneWidget);
    expect(find.byType(DownloadAppScreen), findsNothing);
  });

  testWidgets('desktop web shows the full app', (tester) async {
    _setSurface(tester, const Size(1280, 800));
    await tester.pumpWidget(
      _host(WebMobileGate(forceWeb: true, child: _fullApp())),
    );

    expect(find.byKey(_fullAppKey), findsOneWidget);
    expect(find.byType(DownloadAppScreen), findsNothing);
  });

  testWidgets('phone-sized web shows the download screen', (tester) async {
    _setSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      _host(WebMobileGate(forceWeb: true, child: _fullApp())),
    );

    expect(find.byType(DownloadAppScreen), findsOneWidget);
    expect(find.byKey(_fullAppKey), findsNothing);
    expect(find.text('Get the GTA Gas app'), findsOneWidget);
  });

  testWidgets('a phone in landscape is still caught', (tester) async {
    _setSurface(tester, const Size(844, 390));
    await tester.pumpWidget(
      _host(WebMobileGate(forceWeb: true, child: _fullApp())),
    );

    expect(find.byType(DownloadAppScreen), findsOneWidget);
  });

  testWidgets('continuing on the web reveals the full app', (tester) async {
    _setSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      _host(WebMobileGate(forceWeb: true, child: _fullApp())),
    );

    await tester.tap(find.text('Continue on this site'));
    await tester.pump();

    expect(find.byKey(_fullAppKey), findsOneWidget);
    expect(find.byType(DownloadAppScreen), findsNothing);
  });

  testWidgets('the Play Store button opens the listing', (tester) async {
    final launched = <Uri>[];
    debugUrlLauncherOverride = (uri) async {
      launched.add(uri);
      return true;
    };
    addTearDown(() => debugUrlLauncherOverride = null);
    _setSurface(tester, const Size(390, 844));

    await tester.pumpWidget(_host(DownloadAppScreen(onContinueOnWeb: () {})));
    await tester.tap(find.text('Get it on Google Play'));
    await tester.pump();

    expect(launched, [Uri.parse(AppDownload.playStoreUrl)]);
  });

  testWidgets('a failed launch explains the problem', (tester) async {
    debugUrlLauncherOverride = (uri) async => false;
    addTearDown(() => debugUrlLauncherOverride = null);
    _setSurface(tester, const Size(390, 844));

    await tester.pumpWidget(_host(DownloadAppScreen(onContinueOnWeb: () {})));
    await tester.tap(find.text('Get it on Google Play'));
    await tester.pump();

    expect(find.text('Could not open the store. Try again.'), findsOneWidget);
  });
}
