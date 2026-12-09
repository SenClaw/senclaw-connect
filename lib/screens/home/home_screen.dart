import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/relay_providers.dart';
import '../../core/shell_tab.dart';
import '../../models/session_model.dart';
import '../../models/space_models.dart';
import '../../services/chat_api.dart';
import '../../services/config_service.dart';
import '../../services/language_service.dart';
import '../../services/pending_interactions.dart';
import '../../services/sessions_provider.dart';
import '../../services/space_api.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/interaction_cards.dart';
import '../../widgets/ui/sc_widgets.dart';
import '../other_chat_screen.dart';
import '../sessions_screen.dart';

/// "Trang chủ" tab: what needs the user (open permission / question
/// requests), sessions that are working or were used last, and today's
/// calendar. Everything opens in its own hub.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Map<String, String> _states = const {};
  List<SpaceEvent> _today = const [];
  List<SpaceSchedule> _todaySchedules = const [];
  bool _todayLoaded = false;
  bool _todayFailed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));
    ref.read(sessionsProvider.notifier).refresh();
    // Both go through the relay and run side by side, so one slow request
    // does not hold the other section. A failure affects only its section.
    Future<void> states() async {
      try {
        final st = await ChatApi().fetchAgentStates();
        if (mounted) setState(() => _states = st);
      } catch (_) {}
    }

    Future<void> today() async {
      try {
        final ev = await SpaceApi().listEvents(
          from: start.millisecondsSinceEpoch,
          to: end.millisecondsSinceEpoch,
        );
        ev.sort((a, b) => a.startAt.compareTo(b.startAt));
        if (mounted) {
          setState(() {
            _today = ev;
            _todayFailed = false;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _todayFailed = true);
      }
      if (mounted) setState(() => _todayLoaded = true);
    }

    // Schedules whose next run falls today share the "Hôm nay" list.
    Future<void> schedules() async {
      try {
        final folder = await ConfigService().selectedAgentFolder;
        if (folder == null || folder.isEmpty) return;
        final all = await SpaceApi().listSchedules(folder);
        final due = all.where((x) {
          final t = DateTime.tryParse(x.nextRun ?? '')?.toLocal();
          return x.isActive && t != null && !t.isBefore(start) && t.isBefore(end);
        }).toList();
        if (mounted) setState(() => _todaySchedules = due);
      } catch (_) {}
    }

    await Future.wait([states(), today(), schedules()]);
  }

  void _openSession(SessionInfo s) {
    ref.read(sessionsProvider.notifier).select(s.jid, folder: s.folder);
    ref.read(selectedSessionJidProvider.notifier).state = s.jid;
    ref.read(shellTabProvider.notifier).state = ShellTab.chat;
  }

  /// A schedule's runs land in a chat of its own; open that conversation,
  /// as a chat, rather than the Automations tab.
  void _openScheduleChat(SpaceSchedule x) {
    final jid = scheduleChatJid(x);
    if (jid == null) return _goTo(ShellTab.automations);
    final s = SessionInfo(
      jid: jid,
      name: x.label.isNotEmpty ? x.label : x.prompt,
      folder: x.groupFolder,
      readOnly: true,
      source: 'schedule',
    );
    Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => OtherChatScreen(session: s)));
  }

  void _goTo(ShellTab t) => ref.read(shellTabProvider.notifier).state = t;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final connected = ref.watch(relayConnectedProvider);
    final daemonReady = ref.watch(daemonReadyProvider);
    final waiting = connected && !daemonReady;
    // Reload when the daemon first answers: requests sent before that timed out.
    ref.listen<bool>(daemonReadyProvider, (prev, next) {
      if (next && prev != true) _load();
    });
    // Earlier pairings' chats are history, not something to resume here.
    final sessions = [...ref.watch(sessionsProvider).where((s) => !s.readOnly)]
      ..sort((a, b) => (b.lastActivity ?? 0).compareTo(a.lastActivity ?? 0));
    bool busy(SessionInfo s) => (_states[s.jid] ?? '') == 'processing';
    final running = sessions.where(busy).toList();
    final recent = running.isNotEmpty ? running : sessions.take(3).toList();

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: c.accent,
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              _header(c, connected),
              _askBox(c),
              const SizedBox(height: 18),
              if (waiting) ...[
                const ScDaemonWaitNotice(),
                const SizedBox(height: 8),
              ],
              _needsYou(c),
              ScGroupLabel(
                running.isNotEmpty
                    ? tr('Đang chạy', 'Running')
                    : tr('Gần đây', 'Recent'),
                trailing: InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SessionsScreen()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Text(
                      tr('Tất cả phiên', 'All sessions'),
                      style: TextStyle(color: c.accent, fontSize: 12.5),
                    ),
                  ),
                ),
              ),
              if (recent.isEmpty)
                _emptyLine(
                  c,
                  waiting
                      ? tr(
                          'Phiên sẽ hiện khi SenClaw trả lời',
                          'Sessions appear once SenClaw answers',
                        )
                      : tr('Chưa có phiên nào', 'No sessions yet'),
                )
              else
                for (final s in recent) ...[
                  _sessionCard(c, s, busy(s)),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 8),
              ScGroupLabel(tr('Hôm nay', 'Today')),
              _todayList(c, waiting),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(AppColors c, bool connected) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 10, 0, 12),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/images/logo.png',
            width: 36,
            height: 36,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Trang chủ', 'Home'),
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              Row(
                children: [
                  ScStatusDot(
                    tone: connected ? ScTone.ok : ScTone.warning,
                    size: 7,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    connected
                        ? tr('SenClaw · qua relay', 'SenClaw · via relay')
                        : tr('Mất kết nối', 'Disconnected'),
                    style: TextStyle(color: c.textMuted, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: tr('Tìm phiên', 'Find a session'),
          style: IconButton.styleFrom(
            backgroundColor: c.surface,
            side: BorderSide(color: c.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: Icon(Icons.search, color: c.textSecondary, size: 20),
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const SessionsScreen())),
        ),
      ],
    ),
  );

  Widget _askBox(AppColors c) => Semantics(
    button: true,
    label: tr('Mở chat', 'Open chat'),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _goTo(ShellTab.chat),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.borderStrong.withValues(alpha: 0.6)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr('Hỏi agent bất cứ điều gì…', 'Ask the agent anything…'),
                style: TextStyle(color: c.textMuted),
              ),
            ),
            Icon(Icons.mic_none, color: c.accent, size: 20),
          ],
        ),
      ),
    ),
  );

  /// Open permission / question requests, answerable right here.
  Widget _needsYou(AppColors c) => AnimatedBuilder(
    animation: PendingInteractions.instance,
    builder: (context, _) {
      final items = PendingInteractions.instance.items;
      if (items.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScGroupLabel(
            tr('Cần bạn', 'Needs you'),
            trailing: ScPill(
              '${items.length}',
              tone: ScTone.warning,
              small: true,
            ),
          ),
          for (final it in items) ...[
            _interaction(it),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
        ],
      );
    },
  );

  Widget _interaction(PendingInteraction it) {
    void fail(Object e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('Lỗi gửi phản hồi: $e', 'Error sending response: $e'),
          ),
        ),
      );
    }

    if (it.role == 'permission') {
      return PermissionCard(
        data: it.data,
        resolved: false,
        onRespond: (key, _) {
          PendingInteractions.instance.resolve(it.requestId);
          ChatApi().respondPermission(it.requestId, key).catchError(fail);
        },
      );
    }
    return QuestionCard(
      data: it.data,
      resolved: false,
      onSubmit: (answers) {
        PendingInteractions.instance.resolve(it.requestId);
        ChatApi().respondQuestion(it.requestId, answers).catchError(fail);
      },
    );
  }

  Widget _sessionCard(AppColors c, SessionInfo s, bool isBusy) => ScCard(
    onTap: () => _openSession(s),
    child: Row(
      children: [
        ScStatusDot(
          tone: isBusy
              ? ScTone.accent
              : (s.active ? ScTone.ok : ScTone.neutral),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                isBusy
                    ? tr('Đang làm việc…', 'Working…')
                    : timeAgoEpochMs(s.lastActivity),
                style: TextStyle(color: c.textMuted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        if (s.folder.isNotEmpty)
          Text(s.folder, style: scMono(size: 11, color: c.textMuted)),
      ],
    ),
  );

  Widget _todayList(AppColors c, bool waiting) {
    if (waiting) {
      return _emptyLine(
        c,
        tr(
          'Lịch sẽ hiện khi SenClaw trả lời',
          'The calendar appears once SenClaw answers',
        ),
      );
    }
    if (!_todayLoaded) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (_todayFailed) {
      return _emptyLine(
        c,
        tr(
          'Không tải được lịch — kéo xuống để thử lại',
          'Could not load the calendar — pull to retry',
        ),
      );
    }
    final rows = <(int, Widget)>[
      for (final e in _today)
        (
          e.allDay ? -1 : e.startAt,
          _todayRow(c,
              time: e.allDay
                  ? tr('Cả ngày', 'All day')
                  : hourMinute(DateTime.fromMillisecondsSinceEpoch(e.startAt)),
              title: e.title,
              kind: tr('Lịch', 'Calendar'),
              onTap: () => _goTo(ShellTab.space)),
        ),
      for (final x in _todaySchedules)
        if (DateTime.tryParse(x.nextRun ?? '')?.toLocal() case final t?)
          (
            t.millisecondsSinceEpoch,
            _todayRow(c,
                time: hourMinute(t),
                title: x.label.isNotEmpty ? x.label : x.prompt,
                kind: tr('Lịch trình', 'Schedule'),
                onTap: () => _openScheduleChat(x)),
          ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (rows.isEmpty) {
      return _emptyLine(
        c,
        tr('Không có gì trong hôm nay', 'Nothing scheduled today'),
      );
    }
    return ScListGroup(children: [for (final r in rows) r.$2]);
  }

  Widget _todayRow(
    AppColors c, {
    required String time,
    required String title,
    required String kind,
    required VoidCallback onTap,
  }) =>
      InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(children: [
              SizedBox(
                width: 56,
                child: Text(time, style: scMono(size: 12, color: c.accent)),
              ),
              Expanded(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.textPrimary)),
              ),
              const SizedBox(width: 8),
              ScPill(kind),
            ]),
          ),
        ),
      );

  Widget _emptyLine(AppColors c, String text) => Container(
    padding: const EdgeInsets.symmetric(vertical: 18),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      border: Border.all(color: c.textPrimary.withValues(alpha: 0.12)),
      borderRadius: BorderRadius.circular(AppTokens.rCard),
    ),
    child: Text(text, style: TextStyle(color: c.textMuted, fontSize: 13)),
  );
}
