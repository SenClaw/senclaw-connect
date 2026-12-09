import 'package:flutter_test/flutter_test.dart';
import 'package:senclaw_connect/services/channel_access.dart';

void main() {
  test('a standard level reads and writes its areas, not admin', () {
    final a = ChannelAccess.fromJson({
      'policy': {
        'preset': 'standard',
        'areas': {'chat': 'write', 'space': 'write', 'skills': 'read'},
        'admin': <String>[],
        'approveCards': true,
      }
    });
    expect(a.canWrite('space'), isTrue);
    expect(a.canRead('skills'), isTrue);
    expect(a.canWrite('skills'), isFalse);
    expect(a.canRead('code'), isFalse);
    expect(a.hasAdmin('mcp'), isFalse);
    expect(a.canApprove, isTrue);
  });

  test('an older daemon hides nothing', () {
    expect(ChannelAccess.unknown.canRead('code'), isTrue);
    expect(ChannelAccess.unknown.hasAdmin('mcp'), isTrue);
  });

  test('a refusal names what is missing', () {
    expect(forbiddenMessage('admin:mcp'), contains('MCP'));
    expect(forbiddenMessage('write:space'), contains('Space'));
  });
}
