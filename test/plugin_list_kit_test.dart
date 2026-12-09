import 'package:flutter_test/flutter_test.dart';
import 'package:senclaw_connect/screens/plugins/plugin_list_kit.dart';
import 'package:senclaw_connect/widgets/ui/sc_widgets.dart';

void main() {
  test('search matches every word, in any field, case ignored', () {
    final f = ['agent-browser', 'Use the web through SenClaw', 'bundled'];
    expect(pluginMatches('', f), isTrue);
    expect(pluginMatches('  ', f), isTrue);
    expect(pluginMatches('WEB bundled', f), isTrue);
    expect(pluginMatches('browser clawhub', f), isFalse);
  });

  test('skill sources are labelled as on desktop', () {
    expect(skillSourceLabel('clawhub-managed').label, 'ClawHub');
    expect(skillSourceLabel('app:ai-chat'),
        (label: 'App ai-chat', tone: ScTone.purple));
    expect(skillSourceLabel('global-sema').label, 'Global');
    expect(skillSourceLabel('custom').label, 'custom');
  });
}
