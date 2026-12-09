import 'package:flutter_test/flutter_test.dart';
import 'package:senclaw_connect/models/session_model.dart';
import 'package:senclaw_connect/screens/other_chat_screen.dart';

void main() {
  test('consecutive tool rows fold into one card, messages stay apart', () {
    final rows = ['user', 'tool', 'tool', 'agent', 'tool'];
    final out = groupChatRows(rows, (r) => r == 'tool');
    expect(out, [
      'user',
      ['tool', 'tool'],
      'agent',
      ['tool'],
    ]);
  });

  test('a writable web chat says so', () {
    final s = SessionInfo.fromJson({
      'jid': 'web:main:x',
      'readOnly': true,
      'writable': true,
      'source': 'web',
    });
    expect(s.writable, isTrue);
    expect(SessionInfo.fromJson({'jid': 'web:main:y', 'readOnly': true}).writable, isFalse);
  });
}
