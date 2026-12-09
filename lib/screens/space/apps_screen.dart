import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/space_models.dart';
import '../../services/language_service.dart';
import '../../services/space_api.dart';
import '../../theme/tokens.dart';
import '../../widgets/states.dart';
import '../../widgets/ui/hub_scaffold.dart';
import '../../widgets/ui/sc_widgets.dart';
import 'space_page.dart';
import 'app_webview_screen.dart';

class AppsScreen extends StatelessWidget {
  const AppsScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      SpacePage(title: tr('Ứng dụng', 'Apps'), child: const _AppsTab());
}

// ─── Apps ─────────────────────────────────────────────────────────────────────

class _AppsTab extends StatefulWidget {
  const _AppsTab();

  @override
  State<_AppsTab> createState() => _AppsTabState();
}

class _AppsTabState extends State<_AppsTab>
    with AutomaticKeepAliveClientMixin {
  final _api = SpaceApi();
  List<SpaceApp> _apps = [];
  Map<String, AppUpdateStatus> _updates = {};

  /// Process state by app id; empty when the daemon cannot say.
  Map<String, SpaceAppRuntime> _runtime = {};
  String? _updatingId;
  bool _loading = true;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _apps.isEmpty;
      _error = null;
    });
    var fresh = false;
    // Local-DB paint races the relay fetch in parallel — whichever lands
    // first shows, and the relay result always wins once it arrives.
    if (_apps.isEmpty) {
      unawaited(_api.listAppsCached().then((cached) {
        if (fresh || cached.isEmpty || !mounted || _apps.isNotEmpty) return;
        setState(() {
          _apps = cached;
          _loading = false;
          _error = null;
        });
      }));
    }
    try {
      final a = await _api.listApps();
      fresh = true;
      if (!mounted) return;
      setState(() {
        _apps = a;
        _loading = false;
      });
      _checkUpdates();
      _loadRuntime();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        // Keep the cached view usable when the refresh fails.
        _error = _apps.isEmpty ? '$e' : null;
        _loading = false;
      });
    }
  }

  /// Non-fatal: an unreachable hub just leaves the badges absent.
  Future<void> _checkUpdates() async {
    try {
      final u = await _api.checkAppUpdates();
      if (!mounted) return;
      setState(() => _updates = {for (final s in u) s.id: s});
    } catch (_) {/* leave badges absent */}
  }

  Future<void> _update(SpaceApp a) async {
    setState(() => _updatingId = a.id);
    try {
      final r = await _api.updateApp(a.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(r['updated'] == true
              ? '${a.name} → ${r['latest']}'
              : tr('${a.name} đã ở bản mới nhất',
                  '${a.name} is already up to date'))));
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('Lỗi: $e', 'Error: $e'))));
      }
    } finally {
      if (mounted) setState(() => _updatingId = null);
    }
  }

  Future<void> _register() async {
    final ctrl = TextEditingController();
    final c = context.colors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(tr('Thêm app từ manifest', 'Add app from manifest'),
            style: TextStyle(color: c.textPrimary)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: TextStyle(color: c.textPrimary),
          decoration: InputDecoration(
            labelText: tr('URL manifest', 'Manifest URL'),
            labelStyle: TextStyle(color: c.textMuted),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Huỷ', 'Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Thêm', 'Add'),
                  style: TextStyle(color: c.accent))),
        ],
      ),
    );
    if (ok != true || ctrl.text.trim().isEmpty) return;
    try {
      await _api.registerApp(ctrl.text.trim());
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('Lỗi: $e', 'Error: $e'))));
      }
    }
  }

  void _openApp(SpaceApp a) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AppWebViewScreen(
          appId: a.id, title: a.name, version: a.installedAt),
    ));
  }

  Future<void> _loadRuntime() async {
    try {
      final r = await _api.appStatuses();
      if (mounted) setState(() => _runtime = r);
    } catch (_) {/* an older daemon: group by the enabled flag */}
  }

  /// Running means a live process (or an app the daemon serves itself).
  /// Without a status answer, fall back to the enabled flag.
  bool _isRunning(SpaceApp a) => _runtime[a.id]?.running ?? a.enabled;

  Future<void> _setRunning(SpaceApp a, bool run) async {
    final m = ScaffoldMessenger.of(context);
    try {
      String note = '';
      if (run) {
        await _api.startApp(a.id);
      } else {
        note = await _api.stopApp(a.id);
      }
      await _loadRuntime();
      m.showSnackBar(SnackBar(
          content: Text(run
              ? tr('Đã bật ${a.name}', 'Started ${a.name}')
              : (note.isNotEmpty
                  ? note
                  : tr('Đã tắt ${a.name}', 'Stopped ${a.name}')))));
    } catch (e) {
      // The daemon's reason (a failed start carries the app's log tail).
      m.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _restart(SpaceApp a) async {
    try {
      await _api.restartApp(a.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                tr('Đã khởi động lại ${a.name}', 'Restarted ${a.name}'))));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('Lỗi: $e', 'Error: $e'))));
      }
    }
  }

  Future<void> _delete(SpaceApp a) async {
    final c = context.colors;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(tr('Gỡ app?', 'Remove app?'),
            style: TextStyle(color: c.textPrimary)),
        content: Text(a.name, style: TextStyle(color: c.textSecondary)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Huỷ', 'Cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Gỡ', 'Remove'),
                  style: const TextStyle(color: AppTokens.danger))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.deleteApp(a.id);
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('Lỗi: $e', 'Error: $e'))));
      }
    }
  }

  Future<void> _logs(SpaceApp a) async {
    try {
      final logs = await _api.appLogs(a.id);
      if (!mounted) return;
      final c = context.colors;
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: c.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (_) => FractionallySizedBox(
          heightFactor: 0.85,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Log · ${a.name}',
                    style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Expanded(
                  child: SingleChildScrollView(
                    child: SelectableText(
                      logs.isEmpty ? tr('(trống)', '(empty)') : logs,
                      style: TextStyle(
                          color: c.textSecondary,
                          fontFamily: AppTokens.fontMono,
                          fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('Lỗi: $e', 'Error: $e'))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: hubCreateFab(context, onPressed: _register),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final c = context.colors;
    if (_loading) {
      return LoadingState(text: tr('Đang tải apps…', 'Loading apps…'));
    }
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    if (_apps.isEmpty) {
      return EmptyState(
        icon: Icons.apps_outlined,
        message: tr('Chưa có app', 'No apps yet'),
        hint: tr('Nhấn + để thêm app từ URL manifest',
            'Tap + to add an app from a manifest URL'),
      );
    }
    final running = _apps.where(_isRunning).toList();
    final installed = _apps.where((a) => !_isRunning(a)).toList();
    return RefreshIndicator(
      onRefresh: _load,
      color: c.accent,
      backgroundColor: c.surface,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (running.isNotEmpty) ...[
            ScGroupLabel(tr('Đang chạy', 'Running')),
            _grid([for (final a in running) _tile(a)]),
            const SizedBox(height: 12),
          ],
          ScGroupLabel(tr('Đã cài', 'Installed')),
          _grid([
            for (final a in installed) _tile(a),
            _addTile(),
          ]),
        ],
      ),
    );
  }

  Widget _grid(List<Widget> tiles) => GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 16,
        crossAxisSpacing: 8,
        childAspectRatio: 0.78,
        children: tiles,
      );

  /// Icon tile: the manifest's emoji or initial on a tinted 60×60 square,
  /// name below. Tap opens; long-press lists the other actions.
  Widget _tile(SpaceApp a) {
    final c = context.colors;
    final upd = _updates[a.id];
    final on = _isRunning(a);
    final tone = on
        ? const [ScTone.accent, ScTone.warning, ScTone.ok, ScTone.purple][
            a.name.hashCode.abs() % 4]
        : ScTone.neutral;
    final emoji = a.icon.runes.any((r) => r > 0x2000);
    return Semantics(
      button: true,
      label: a.name,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        // A stopped server app has nothing to show yet: offer Start first.
        onTap: () => (_runtime[a.id]?.canStartStop ?? false) &&
                !_runtime[a.id]!.running
            ? _actions(a)
            : _openApp(a),
        onLongPress: () => _actions(a),
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? tone.bg(c) : c.surfaceAlt,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                emoji
                    ? a.icon
                    : (a.name.isEmpty
                        ? '?'
                        : a.name.characters.first.toUpperCase()),
                style: TextStyle(
                    color: on ? tone.fg(c) : c.textSecondary,
                    fontSize: emoji ? 26 : 20,
                    fontWeight: FontWeight.w700),
              ),
            ),
            if (_updatingId == a.id)
              const Positioned(
                right: -4,
                top: -4,
                child: SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (upd?.hasUpdate ?? false)
              const Positioned(
                  right: -2, top: -2, child: ScStatusDot(tone: ScTone.warning, size: 10)),
          ]),
          const SizedBox(height: 6),
          Text(a.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: on ? c.textPrimary : c.textSecondary,
                  fontSize: 12)),
        ]),
      ),
    );
  }

  Widget _addTile() {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: _register,
      child: Column(children: [
        Container(
          width: 60,
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: c.textPrimary.withValues(alpha: 0.2), width: 1.5),
          ),
          child: Icon(Icons.add, color: c.textSecondary),
        ),
        const SizedBox(height: 6),
        Text(tr('Thêm', 'Add'),
            style: TextStyle(color: c.textMuted, fontSize: 12)),
      ]),
    );
  }

  Future<void> _actions(SpaceApp a) async {
    final c = context.colors;
    final upd = _updates[a.id];
    final rt = _runtime[a.id];
    final v = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: c.surface,
      builder: (ctx) {
        Widget item(String value, IconData icon, String label, {Color? color}) =>
            ListTile(
              leading: Icon(icon, color: color ?? c.textSecondary),
              title: Text(label, style: TextStyle(color: color ?? c.textPrimary)),
              onTap: () => Navigator.pop(ctx, value),
            );
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              title: Text(a.name,
                  style: TextStyle(
                      color: c.textPrimary, fontWeight: FontWeight.w600)),
              subtitle: a.description.isEmpty
                  ? null
                  : Text(a.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.textMuted, fontSize: 12)),
            ),
            item('open', Icons.open_in_new, tr('Mở', 'Open')),
            if (rt?.canStartStop ?? false)
              rt!.running
                  ? item('stop', Icons.stop_circle_outlined, tr('Tắt', 'Stop'))
                  : item('start', Icons.play_circle_outline, tr('Bật', 'Start'),
                      color: c.accent),
            if (upd?.hasUpdate ?? false)
              item('update', Icons.system_update_alt,
                  tr('Cập nhật ${upd!.installed ?? '?'} → ${upd.latest}',
                      'Update ${upd.installed ?? '?'} → ${upd.latest}'),
                  color: c.accent),
            item('restart', Icons.restart_alt, tr('Khởi động lại', 'Restart')),
            item('logs', Icons.article_outlined, tr('Xem log', 'View logs')),
            item('delete', Icons.delete_outline, tr('Gỡ', 'Remove'),
                color: AppTokens.danger),
          ]),
        );
      },
    );
    if (v == 'open') _openApp(a);
    if (v == 'update') _update(a);
    if (v == 'start') _setRunning(a, true);
    if (v == 'stop') _setRunning(a, false);
    if (v == 'restart') _restart(a);
    if (v == 'logs') _logs(a);
    if (v == 'delete') _delete(a);
  }
}
