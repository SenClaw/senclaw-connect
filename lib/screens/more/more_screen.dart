import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/config_service.dart';
import '../../services/language_service.dart';
import '../../services/notification_service.dart';
import '../../services/relay_manager.dart';
import '../../services/settings_provider.dart';
import '../../theme/theme_mode_provider.dart';
import '../../theme/tokens.dart';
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
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final themeMode = ref.watch(themeModeProvider);
    final codeAvailable =
        ref.watch(codeSessionsAvailableProvider).valueOrNull ?? false;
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
                  onTap: () => push(const CodeScreen()),
                ),
              ScRow(
                leading:
                    const ScIconTile(Icons.groups_outlined, tone: ScTone.purple),
                title: 'Cowork',
                onTap: () => push(const CoworkScreen()),
              ),
            ]),
            const SizedBox(height: 10),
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
            ScGroupLabel(tr('Mở rộng', 'Extensions')),
            ScListGroup(children: [
              ScRow(
                leading: const ScIconTile(Icons.extension_outlined,
                    tone: ScTone.warning),
                title: tr('Plugin và skill', 'Plugins and skills'),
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
            ScGroupLabel(tr('Trạng thái', 'Status')),
            ScListGroup(children: [
              ScRow(
                leading: const ScIconTile(Icons.bar_chart, tone: ScTone.accent),
                title: tr('Mức dùng', 'Usage'),
                onTap: () => push(const UsageScreen()),
              ),
            ]),
            const SizedBox(height: 10),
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

/// Vietnamese / English, backed by [LanguageService].
class _LanguageRow extends StatelessWidget {
  const _LanguageRow();

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: LanguageService(),
        builder: (context, _) {
          final code = LanguageService().currentLocale.languageCode;
          return ScRow(
            title: tr('Ngôn ngữ', 'Language'),
            trailing: ScSegmented(
              dense: true,
              labels: const ['Tiếng Việt', 'English'],
              index: code == 'en' ? 1 : 0,
              onChanged: (i) => LanguageService().setLanguage(i == 1 ? 'en' : 'vi'),
            ),
          );
        },
      );
}

/// Connection status + re-pair + disconnect, the only "account" controls a
/// remote control client needs.
class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard();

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
                            connected
                                ? tr('Đã kết nối · $profiles profile',
                                    'Connected · $profiles profiles')
                                : t('disconnected'),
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
        subtitle: tr('Tự đồng bộ ngầm khi app đang chạy',
            'Auto-sync in the background while the app runs'),
        trailing: Switch(
          value: bg,
          onChanged: (v) =>
              ref.read(backgroundSyncEnabledProvider.notifier).set(v),
        ),
      ),
      if (bg) ...[
        divider,
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(children: [
            Text(tr('Chu kỳ', 'Interval'),
                style: TextStyle(color: c.textSecondary, fontSize: 13)),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in kSyncIntervals)
                  ScChip(
                    label: label(m),
                    selected: m == interval,
                    onTap: () => ref.read(syncIntervalProvider.notifier).set(m),
                  ),
              ]),
            ),
          ]),
        ),
      ],
    ]);
  }
}
