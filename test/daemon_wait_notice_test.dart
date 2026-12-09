import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:senclaw_connect/core/prefs.dart';
import 'package:senclaw_connect/core/relay_providers.dart';
import 'package:senclaw_connect/screens/sessions_screen.dart';
import 'package:senclaw_connect/widgets/ui/sc_widgets.dart';

/// Hub up, daemon silent: the session list must say it is waiting for
/// SenClaw rather than claim there are no sessions.
void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (_) async => null);
  });

  Future<void> pump(WidgetTester tester, {required bool daemonReady}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        relayConnectedProvider.overrideWithValue(true),
        daemonReadyProvider.overrideWithValue(daemonReady),
      ],
      child: const MaterialApp(home: SessionsScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('shows the wait notice while the daemon is silent',
      (tester) async {
    await pump(tester, daemonReady: false);
    expect(find.byType(ScDaemonWaitNotice), findsOneWidget);
  });

  testWidgets('shows the empty state once the daemon answered',
      (tester) async {
    await pump(tester, daemonReady: true);
    expect(find.byType(ScDaemonWaitNotice), findsNothing);
  });
}
