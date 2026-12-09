import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/space_models.dart';
import '../../services/config_service.dart';
import '../../services/language_service.dart';
import '../../services/space_api.dart';
import '../../theme/tokens.dart';
import '../../widgets/states.dart';
import '../../util/format.dart';
import '../../widgets/ui/hub_scaffold.dart';
import '../../widgets/ui/sc_widgets.dart';
import 'space_page.dart';

class SchedulesScreen extends StatelessWidget {
  const SchedulesScreen({super.key});
  @override
  Widget build(BuildContext context) => SpacePage(
      title: tr('Lịch trình', 'Schedules'), child: const _SchedulesTab());
}

// ─── Schedules ─────────────────────────────────────────────────────────────

class _SchedulesTab extends StatefulWidget {
  const _SchedulesTab();

  @override
  State<_SchedulesTab> createState() => _SchedulesTabState();
}

class _SchedulesTabState extends State<_SchedulesTab>
    with AutomaticKeepAliveClientMixin {
  final _api = SpaceApi();
  final _config = ConfigService();

  List<SpaceSchedule> _schedules = [];
  bool _loading = true;
  String? _error;
  String? _groupFolder;
  String? _chatJid;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _resolveContext() async {
    _groupFolder = await _config.selectedAgentFolder;
    final cid = await _config.channelId;
    _chatJid = cid == null ? null : 'app:$cid:user:mobile-app';
  }

  Future<void> _load() async {
    setState(() {
      _loading = _schedules.isEmpty;
      _error = null;
    });
    try {
      await _resolveContext();
      final folder = _groupFolder;
      if (folder == null || folder.isEmpty) {
        if (!mounted) return;
        setState(() => _loading = false);
        return;
      }
      var fresh = false;
      // Local-DB paint races the relay fetch in parallel — the relay
      // result always wins once it arrives.
      if (_schedules.isEmpty) {
        unawaited(_api.listSchedulesCached(folder).then((cached) {
          if (fresh || cached.isEmpty || !mounted) return;
          if (_schedules.isNotEmpty) return;
          setState(() {
            _schedules = cached;
            _loading = false;
            _error = null;
          });
        }));
      }
      final schedules = await _api.listSchedules(folder);
      fresh = true;
      if (!mounted) return;
      setState(() {
        _schedules = schedules;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        // Keep the cached view usable when the refresh fails.
        _error = _schedules.isEmpty ? '$e' : null;
        _loading = false;
      });
    }
  }

  Future<void> _create() async {
    final folder = _groupFolder;
    final jid = _chatJid;
    if (folder == null || jid == null) return;
    final promptCtrl = TextEditingController();
    final cronCtrl = TextEditingController(text: '0 9 * * *');
    final c = context.colors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(tr('Lịch trình mới', 'New schedule'),
            style: TextStyle(color: c.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: promptCtrl,
              maxLines: 3,
              style: TextStyle(color: c.textPrimary),
              decoration: InputDecoration(
                labelText: tr('Nội dung yêu cầu agent', 'Prompt for the agent'),
                labelStyle: TextStyle(color: c.textMuted),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: cronCtrl,
              style: TextStyle(color: c.textPrimary, fontFamily: AppTokens.fontMono),
              decoration: InputDecoration(
                labelText: tr('Cron (vd: 0 9 * * *)', 'Cron (e.g. 0 9 * * *)'),
                labelStyle: TextStyle(color: c.textMuted),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Huỷ', 'Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Tạo', 'Create'),
                  style: TextStyle(color: c.accent))),
        ],
      ),
    );
    if (ok != true) return;
    final prompt = promptCtrl.text.trim();
    final cron = cronCtrl.text.trim();
    if (prompt.isEmpty || cron.isEmpty) return;
    try {
      await _api.createSchedule(
        prompt: prompt,
        cron: cron,
        groupFolder: folder,
        chatJid: jid,
      );
      _load();
    } catch (e) {
      _fail('Lỗi tạo', 'Create error', e);
    }
  }

  /// Shows the daemon's refusal as it sent it, so the user knows why.
  void _fail(String vi, String en, Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr('$vi: $e', '$en: $e'))));
  }

  Future<void> _cancel(SpaceSchedule s) async {
    final c = context.colors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(tr('Xoá lịch trình?', 'Delete this schedule?')),
        content: Text(_title(s)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Huỷ', 'Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Xoá', 'Delete'),
                  style: const TextStyle(color: AppTokens.danger))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.cancelSchedule(s.id, s.groupFolder);
      _load();
    } catch (e) {
      _fail('Lỗi xoá', 'Delete error', e);
    }
  }

  Future<void> _toggle(SpaceSchedule s, bool on) async {
    try {
      await _api.setScheduleStatus(s.id, on ? 'active' : 'paused');
      _load();
    } catch (e) {
      _fail('Lỗi đổi trạng thái', 'Status change error', e);
    }
  }

  Future<void> _runNow(SpaceSchedule s) async {
    try {
      await _api.runScheduleNow(s.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('Đã gửi lệnh chạy “${_title(s)}”',
              'Asked “${_title(s)}” to run'))));
      _load();
    } catch (e) {
      _fail('Lỗi chạy', 'Run error', e);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final canCreate = (_groupFolder?.isNotEmpty ?? false) && _chatJid != null;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton:
          hubCreateFab(context, onPressed: canCreate ? _create : null),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return LoadingState(
          text: tr('Đang tải lịch trình…', 'Loading schedules…'));
    }
    if (_groupFolder == null || _groupFolder!.isEmpty) {
      return EmptyState(
        icon: Icons.schedule,
        message: tr('Chưa chọn agent', 'No agent selected'),
        hint: tr('Mở tab Chat và chọn một agent trước để quản lý lịch trình',
            'Open the Chat tab and pick an agent first to manage schedules'),
      );
    }
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    if (_schedules.isEmpty) {
      return EmptyState(
        icon: Icons.event_repeat,
        message: tr('Chưa có lịch trình', 'No schedules yet'),
        hint: tr('Nhấn + Lịch trình để tạo tác vụ định kỳ cho agent',
            'Tap + Schedule to create a recurring task for the agent'),
      );
    }
    final c = context.colors;
    final on = _schedules.where((s) => s.isActive).length;
    final paused = _schedules.where((s) => s.isPaused).length;
    final failed = _schedules.where((s) => s.lastStatus == 'error').length;
    return RefreshIndicator(
      onRefresh: _load,
      color: c.accent,
      backgroundColor: c.surface,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
        children: [
          Row(children: [
            Expanded(child: _stat(c, tr('Đang bật', 'On'), '$on')),
            const SizedBox(width: 8),
            Expanded(child: _stat(c, tr('Tạm dừng', 'Paused'), '$paused')),
            const SizedBox(width: 8),
            Expanded(
                child: _stat(c, tr('Lỗi', 'Failed'), '$failed',
                    color: failed > 0 ? AppTokens.danger : null)),
          ]),
          const SizedBox(height: 12),
          ScGroupLabel(tr('Lịch trình', 'Schedules')),
          for (final s in _schedules) ...[
            _scheduleCard(s),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _stat(AppColors c, String label, String value, {Color? color}) =>
      ScCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: c.textMuted, fontSize: 12)),
            const SizedBox(height: 2),
            Text(value,
                style: TextStyle(
                    color: color ?? c.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );

  String _title(SpaceSchedule s) =>
      s.label.trim().isNotEmpty ? s.label.trim() : s.prompt.trim();

  /// "cron · 0 12 * * * · lần tới hôm nay 12:00".
  String _when(SpaceSchedule s) {
    final parts = <String>[
      if (s.scheduleValue.isNotEmpty) s.scheduleValue,
      if (s.isActive && (s.nextRun ?? '').isNotEmpty)
        tr('lần tới ${dayTimeLabelIso(s.nextRun)}',
            'next ${dayTimeLabelIso(s.nextRun)}'),
    ];
    return parts.join(' · ');
  }

  Widget _scheduleCard(SpaceSchedule s) {
    final c = context.colors;
    final last = s.lastStatus;
    final lastAt = dayTimeLabelIso(s.lastRun);
    final (String, ScTone)? pill = s.isPaused
        ? (tr('tạm dừng', 'paused'), ScTone.neutral)
        : last == 'error'
            ? (tr('lỗi', 'failed'), ScTone.danger)
            : last == 'success'
                ? (tr('lần trước ổn', 'last run ok'), ScTone.ok)
                : !s.isActive
                    ? (s.status, ScTone.neutral)
                    : null;
    return GestureDetector(
      onLongPress: () => _cancel(s),
      child: ScCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_title(s),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600)),
                    if (_when(s).isNotEmpty)
                      Text(_when(s),
                          style:
                              TextStyle(color: c.textMuted, fontSize: 12.5)),
                  ],
                ),
              ),
              if (s.isActive || s.isPaused)
                Switch(
                  value: s.isActive,
                  onChanged: (v) => _toggle(s, v),
                ),
              PopupMenuButton<String>(
                tooltip: tr('Thêm', 'More'),
                icon: Icon(Icons.more_vert, size: 18, color: c.textMuted),
                onSelected: (v) {
                  if (v == 'delete') _cancel(s);
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                      value: 'delete',
                      child: Text(tr('Xoá', 'Delete'),
                          style: const TextStyle(color: AppTokens.danger))),
                ],
              ),
            ]),
            if (pill != null || lastAt.isNotEmpty || s.isActive) ...[
              const SizedBox(height: 8),
              Row(children: [
                if (pill != null) ...[
                  ScPill(pill.$1, tone: pill.$2),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(lastAt,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: scMono(size: 11, color: c.textMuted)),
                ),
                if (s.isActive)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: const TextStyle(fontFamily: AppTokens.fontSans,
                          fontSize: 12.5, fontWeight: FontWeight.w500),
                    ),
                    onPressed: () => _runNow(s),
                    child: Text(last == 'error'
                        ? tr('Thử lại', 'Retry')
                        : tr('Chạy ngay', 'Run now')),
                  ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}
