import 'package:flutter_test/flutter_test.dart';
import 'package:senclaw_connect/models/session_model.dart';

void main() {
  test('a chat from an earlier pairing reads as read-only', () {
    final s = SessionInfo.fromJson({
      'jid': 'app:ch_20d27e6fb350e8cc:user:mobile-app',
      'name': '',
      'lastActivity': 1780500000000,
      'active': false,
      'readOnly': true,
    });
    expect(s.readOnly, isTrue);
    expect(s.lastActivity, 1780500000000);
  });

  test('a session from a daemon that predates the flag is writable', () {
    final s = SessionInfo.fromJson({'jid': 'app:ch_x:user:y', 'name': 'Chat'});
    expect(s.readOnly, isFalse);
    expect(s.source, 'app');
  });

  test('a web chat carries its source', () {
    final s = SessionInfo.fromJson({
      'jid': 'web:main:mqjccptn',
      'name': 'Giá vàng',
      'readOnly': true,
      'source': 'web',
    });
    expect(s.source, 'web');
  });
}
