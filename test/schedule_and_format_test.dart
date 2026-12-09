import 'package:flutter_test/flutter_test.dart';
import 'package:senclaw_connect/models/space_models.dart';
import 'package:senclaw_connect/services/pairing_link.dart';
import 'package:senclaw_connect/services/language_service.dart';
import 'package:senclaw_connect/util/format.dart';

void main() {
  group('dayTimeLabel', () {
    final now = DateTime(2026, 12, 9, 21, 0);
    final vi = LanguageService().isVietnamese;

    test('names today, tomorrow and yesterday', () {
      expect(dayTimeLabel(DateTime(2026, 12, 9, 12, 0), now: now),
          vi ? 'hôm nay 12:00' : 'today 12:00');
      expect(dayTimeLabel(DateTime(2026, 12, 10, 9, 5), now: now),
          vi ? 'mai 09:05' : 'tomorrow 09:05');
      expect(dayTimeLabel(DateTime(2026, 12, 8, 18, 0), now: now),
          vi ? 'hôm qua 18:00' : 'yesterday 18:00');
    });

    test('falls back to day/month for other days', () {
      expect(dayTimeLabel(DateTime(2026, 12, 6, 8, 0), now: now),
          '06/12 08:00');
    });

    test('ISO input that does not parse gives an empty label', () {
      expect(dayTimeLabelIso(null), '');
      expect(dayTimeLabelIso('not a date'), '');
    });
  });

  group('SpaceSchedule.fromJson', () {
    test('reads label, last run outcome and pause state', () {
      final s = SpaceSchedule.fromJson({
        'id': 't1',
        'label': 'Tóm tắt email',
        'prompt': 'Summarise the inbox',
        'group_folder': 'schedule_t1',
        'schedule_type': 'cron',
        'schedule_value': '0 12 * * *',
        'status': 'paused',
        'next_run': '2026-12-10T05:00:00Z',
        'last_run': '2026-12-09T05:00:00Z',
        'last_status': 'error',
      });
      expect(s.label, 'Tóm tắt email');
      expect(s.lastStatus, 'error');
      expect(s.isPaused, isTrue);
      expect(s.isActive, isFalse);
    });

    test('treats pending as active and tolerates missing fields', () {
      final s = SpaceSchedule.fromJson({'id': 't2', 'status': 'pending'});
      expect(s.isActive, isTrue);
      expect(s.label, '');
      expect(s.lastStatus, isNull);
    });
  });

  test('pairing refuses a link that is not a connect link', () async {
    expect(await verifyAndSavePairing('https://example.com/connect?cid=x'),
        isNotNull);
    expect(await verifyAndSavePairing('senclaw://other?cid=x'), isNotNull);
  });

  test('compactCount shortens thousands and millions', () {
    expect(compactCount(950), '950');
    expect(compactCount(1234), '1.2K');
    expect(compactCount(1200000), '1.2M');
  });

  test('app status: only server apps can be started or stopped', () {
    final m = SpaceAppRuntime.parseStatus({
      'apps': [
        {'id': 'crm', 'kind': 'server', 'running': false, 'userStopped': true},
        {'id': 'notes', 'kind': 'static', 'running': true},
        {'kind': 'server'},
      ],
    });
    expect(m.keys, ['crm', 'notes']);
    expect(m['crm']!.canStartStop, isTrue);
    expect(m['crm']!.running, isFalse);
    expect(m['crm']!.userStopped, isTrue);
    expect(m['notes']!.canStartStop, isFalse);
    expect(SpaceAppRuntime.parseStatus('nope'), isEmpty);
  });

  test('a schedule opens the chat its runs land in', () {
    SpaceSchedule sch(String folder, [String? jid]) => SpaceSchedule.fromJson(
        {'id': 'a533a752', 'group_folder': folder, 'chat_jid': ?jid});
    expect(scheduleChatJid(sch('schedule_779903fe', 'schedule:779903fe')),
        'schedule:779903fe');
    // An older daemon without chat_jid: the folder names the chat, never the
    // schedule's own id.
    expect(scheduleChatJid(sch('schedule_779903fe')), 'schedule:779903fe');
    expect(scheduleChatJid(sch('main', 'web:main')), 'web:main');
    expect(scheduleChatJid(sch('main')), isNull);
    expect(scheduleChatJid(sch('default', 'default')), isNull);
  });
}
