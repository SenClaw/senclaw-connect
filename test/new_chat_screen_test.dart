import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senclaw_connect/core/prefs.dart';
import 'package:senclaw_connect/screens/new_chat_screen.dart';
import 'package:senclaw_connect/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a chat is refused only once the daemon said the channel has no profile', () {
    expect(NewChatScreen.noProfileBound(listReceived: true, count: 0), isTrue);
    expect(NewChatScreen.noProfileBound(listReceived: false, count: 0), isFalse);
    expect(NewChatScreen.noProfileBound(listReceived: true, count: 2), isFalse);
  });

  testWidgets(
      'a chat can be started before the profile list arrives; the daemon '
      'binds it to the channel default', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    NewChatResult? result;
    await tester.pumpWidget(ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        theme: AppTheme.dark(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push<NewChatResult>(
                MaterialPageRoute(
                    builder: (_) => const NewChatScreen(agents: [])),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Xin chào');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_upward));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.agentFolder, '');
    expect(result!.message, 'Xin chào');
  });
}
