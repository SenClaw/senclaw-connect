import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/api_client.dart';
import '../../services/code_api.dart';
import '../../services/cowork_api.dart';
import '../../services/plugins_api.dart';
import '../../services/usage_api.dart';
import '../../util/format.dart';
import '../../services/config_service.dart';
import '../../services/language_service.dart';
import '../../services/notification_service.dart';
import '../../services/relay_manager.dart';
import '../../services/settings_provider.dart';
import '../../theme/theme_mode_provider.dart';
import '../../theme/tokens.dart';
import '../../services/channel_access.dart';
import '../../services/code_availability_provider.dart';
import '../../widgets/ui/sc_widgets.dart';
import '../code/code_screen.dart';
import '../cognitive/cognitive_screen.dart';
import '../cowork/cowork_screen.dart';
import '../kits/kits_screen.dart';
import '../patterns/patterns_screen.dart';
import '../plugins/plugins_screen.dart';
import '../usage/usage_screen.dart';
import '../wiki/wiki_screen.dart';
import '../connection_qr_screen.dart';
import '../welcome_screen.dart';

/// "Thêm" hub: the connection card, every secondary destination grouped as on
/// the desktop rail (Làm việc · Tri thức · Mở rộng · Trạng thái), then the
/// client-side settings. The remote client has no daemon configuration.
class MoreScreen extends ConsumerStatefulWidget {
  const MoreScreen({super.key});

  @override
  ConsumerState<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends ConsumerState<MoreScreen> {
  // Row values from the design ("2 nhóm", "18", "1,2M token / 7 ngày").
  // Each loads on its own; one that fails just leaves its row without one.
  int? _codeOpen;
  int? _teams;
  int? _skills;
  int? _weekTokens;

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    Future<void> one<T>(Future<T> f, void Function(T) apply) async {
      try {
        final v = await f;
        if (mounted) setState(() => apply(v));
      } catch (_) {}
    }

    await Future.wait([
      one(CodeApi().listSessions(), (v) => _codeOpen = v.length),
      one(CoworkApi().listTeams(), (v) => _teams = v.length),
      one(PluginsApi().listSkills(), (v) => _skills = v.length),
      one(UsageApi().overview(), (v) => _weekTokens = v.week.totalTokens),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final themeMode = ref.watch(themeModeProvider);
    // What this device's access level allows; screens it would refuse are
    // left out rather than opened to an error.
    final access = ref.watch(channelAccessProvider).valueOrNull ?? ChannelAccess.unknown;
    final codeAvailable =
        (ref.watch(codeSessionsAvailableProvider).valueOrNull ?? false) && access.canRead('code');
    void push(Widget screen) => Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: _Title(),
            ),
            const _ConnectionCard(),
            const SizedBox(height: 10),
            ScGroupLabel(tr('Làm việc', 'Work')),
            ScListGroup(children: [
              if (codeAvailable)
                ScRow(
                  leading: const ScIconTile(Icons.code, tone: ScTone.ok),
                  title: tr('Phiên code', 'Code sessions'),
                  value: (_codeOpen ?? 0) > 0
                      ? tr('$_codeOpen đang mở', '$_codeOpen open')
                      : null,
                  onTap: () => push(const CodeScreen()),
                ),
              if (access.canRead('cowork'))
              ScRow(
                leading:
                    const ScIconTile(Icons.groups_outlined, tone: ScTone.purple),
                title: 'Cowork',
                value: _teams == null ? null : tr('$_teams nhóm', '$_teams teams'),
                onTap: () => push(const CoworkScreen()),
              ),
            ]),
            const SizedBox(height: 10),
            if (access.canRead('wiki')) ...[
            ScGroupLabel(tr('Tri thức', 'Knowledge')),
            ScListGroup(children: [
              ScRow(
                leading: const ScIconTile(Icons.menu_book_outlined,
                    tone: ScTone.accent),
                title: 'Wiki',
                onTap: () => push(const WikiScreen()),
              ),
              ScRow(
                leading: const ScIconTile(Icons.hub_outlined, tone: ScTone.accent),
                title: tr('Tri thức và trí nhớ', 'Knowledge and memory'),
                onTap: () => push(const CognitiveScreen()),
              ),
            ]),
            const SizedBox(height: 10),
            ],
            if (access.canRead('skills')) ...[
            ScGroupLabel(tr('Mở rộng', 'Extensions')),
            ScListGroup(children: [
              ScRow(
                leading: const ScIconTile(Icons.extension_outlined,
                    tone: ScTone.warning),
                title: tr('Plugin và skill', 'Plugins and skills'),
                value: _skills?.toString(),
                onTap: () => push(const PluginsScreen()),
              ),
              ScRow(
                leading: const ScIconTile(Icons.auto_awesome_outlined),
                title: 'Pattern',
                onTap: () => push(const PatternsScreen()),
              ),
              ScRow(
                leading: const ScIconTile(Icons.inventory_2_outlined),
                title: 'Kit',
                onTap: () => push(const KitsScreen()),
              ),
            ]),
            const SizedBox(height: 10),
            ],
            if (access.canRead('usage')) ...[
            ScGroupLabel(tr('Trạng thái', 'Status')),
            ScListGroup(children: [
              ScRow(
                leading: const ScIconTile(Icons.bar_chart, tone: ScTone.accent),
                title: tr('Mức dùng', 'Usage'),
                value: _weekTokens == null
                    ? null
                    : tr('${compactCount(_weekTokens!)} token / 7 ngày',
                        '${compactCount(_weekTokens!)} tokens / 7 days'),
                onTap: () => push(const UsageScreen()),
              ),
            ]),
            const SizedBox(height: 10),
            ],
            ScGroupLabel(tr('Cài đặt', 'Settings')),
            ScListGroup(children: [
              ScRow(
                title: tr('Giao diện', 'Theme'),
                trailing: ScSegmented(
                  dense: true,
                  labels: [
                    tr('Tối', 'Dark'),
                    tr('Sáng', 'Light'),
                    tr('Hệ thống', 'System')
                  ],
                  index: switch (themeMode) {
                    ThemeMode.dark => 0,
                    ThemeMode.light => 1,
                    ThemeMode.system => 2,
                  },
                  onChanged: (i) => ref.read(themeModeProvider.notifier).set(
                      const [ThemeMode.dark, ThemeMode.light, ThemeMode.system][i]),
                ),
              ),
              const _LanguageRow(),
              const _NotifySyncRows(),
            ]),
          ],
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title();
  @override
  Widget build(BuildContext context) => Text(tr('Thêm', 'More'),
      style: TextStyle(
          color: context.colors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700));
}

/// Vietnamese / English, backed by [LanguageService]: the current language
/// as the row's value, picked from a sheet.
class _LanguageRow extends StatelessWidget {
  const _LanguageRow();

  static const _names = {'vi': 'Tiếng Việt', 'en': 'English'};

  Future<void> _pick(BuildContext context, String current) async {
    final picked = await _pickFromSheet<String>(
      context,
      title: tr('Ngôn ngữ', 'Language'),
      options: [for (final e in _names.entries) (e.key, e.value)],
      selected: current,
    );
    if (picked != null) LanguageService().setLanguage(picked);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: LanguageService(),
        builder: (context, _) {
          final code =
              LanguageService().currentLocale.languageCode == 'en' ? 'en' : 'vi';
          return ScRow(
            title: tr('Ngôn ngữ', 'Language'),
            value: _names[code],
            onTap: () => _pick(context, code),
          );
        },
      );
}

/// A bottom sheet listing [options] (value, label) with a check on
/// [selected]; returns the tapped value.
Future<T?> _pickFromSheet<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> options,
  required T selected,
}) {
  final c = context.colors;
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: c.surface,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(title,
                style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600)),
          ),
        ),
        for (final o in options)
          ListTile(
            title: Text(o.$2, style: TextStyle(color: c.textPrimary)),
            trailing:
                o.$1 == selected ? Icon(Icons.check, color: c.accent) : null,
            onTap: () => Navigator.pop(ctx, o.$1),
          ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}

/// Connection status + re-pair + disconnect, the only "account" controls a
/// remote control client needs.
class _ConnectionCard extends StatefulWidget {
  const _ConnectionCard();

  @override
  State<_ConnectionCard> createState() => _ConnectionCardState();
}

class _ConnectionCardState extends State<_ConnectionCard> {
  /// Daemon build version from `GET /api/system/version`, once it answers.
  String? _version;
  bool _asked = false;

  void _askVersion() {
    if (_asked) return;
    _asked = true;
    ApiClient().getObject('/api/system/version').then((v) {
      final ver = (v['version'] ?? '').toString();
      if (mounted && ver.isNotEmpty) setState(() => _version = ver);
    }).catchError((_) {
      // Older daemons or a slow relay: ask again on the next connect.
      _asked = false;
    });
  }

  Future<void> _confirmDisconnect(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('logout_confirm_title')),
        content: Text(t('logout_confirm_msg')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('logout'),
                style: const TextStyle(color: AppTokens.danger)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await RelayManager().shutdown();
    await ConfigService().clearAll();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedBuilder(
      animation: RelayManager(),
      builder: (context, _) {
        final connected = RelayManager().connected;
        final profiles = RelayManager().agents.length;
        if (connected) _askVersion();
        return ScCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: Image.asset('assets/images/logo.png',
                      width: 42, height: 42, fit: BoxFit.cover),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('SenClaw',
                          style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600)),
                      Row(children: [
                        ScStatusDot(
                            tone: connected ? ScTone.ok : ScTone.warning,
                            size: 7),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            !connected
                                ? t('disconnected')
                                : _version != null
                                    ? tr('Đã kết nối · daemon $_version',
                                        'Connected · daemon $_version')
                                    : tr('Đã kết nối · $profiles profile',
                                        'Connected · $profiles profiles'),
                            style:
                                TextStyle(color: c.textMuted, fontSize: 12.5),
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const ConnectionQRScreen())),
                    child: Text(tr('Ghép lại / Mã QR', 'Re-pair / QR')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppTokens.danger),
                    onPressed: () => _confirmDisconnect(context),
                    child: Text(tr('Ngắt kết nối', 'Disconnect')),
                  ),
                ),
              ]),
            ],
          ),
        );
      },
    );
  }
}

/// Notification toggle + periodic background-sync toggle and interval picker,
/// as rows inside the settings group.
class _NotifySyncRows extends ConsumerWidget {
  const _NotifySyncRows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final notif = ref.watch(notificationsEnabledProvider);
    final bg = ref.watch(backgroundSyncEnabledProvider);
    final interval = ref.watch(syncIntervalProvider);
    String label(int m) => m >= 60
        ? '${m ~/ 60} ${tr('giờ', 'h')}'
        : '$m ${tr('phút', 'min')}';
    final divider =
        Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: 0.06));

    return Column(mainAxisSize: MainAxisSize.min, children: [
      ScRow(
        title: tr('Thông báo', 'Notifications'),
        subtitle: tr('Khi agent nhắn, xin quyền hoặc hỏi bạn',
            'When the agent replies, asks permission or asks you'),
        trailing: Switch(
          value: notif,
          onChanged: (v) async {
            ref.read(notificationsEnabledProvider.notifier).set(v);
            if (v && NotificationService().supported) {
              final granted = await NotificationService().requestPermission();
              if (!granted && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(tr('Chưa cấp quyền thông báo',
                        'Notification permission not granted'))));
              }
            }
          },
        ),
      ),
      divider,
      ScRow(
        title: tr('Đồng bộ định kỳ', 'Periodic sync'),
        value: bg ? label(interval) : tr('Tắt', 'Off'),
        onTap: () async {
          final picked = await _pickFromSheet<int>(
            context,
            title: tr('Đồng bộ định kỳ', 'Periodic sync'),
            options: [
              (0, tr('Tắt', 'Off')),
              for (final m in kSyncIntervals) (m, label(m)),
            ],
            selected: bg ? interval : 0,
          );
          if (picked == null) return;
          ref.read(backgroundSyncEnabledProvider.notifier).set(picked != 0);
          if (picked != 0) ref.read(syncIntervalProvider.notifier).set(picked);
        },
      ),
    ]);
  }
}
