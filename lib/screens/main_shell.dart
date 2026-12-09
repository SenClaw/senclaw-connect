import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/background_sync_service.dart';
import '../services/notification_service.dart';
import '../services/relay_manager.dart';
import '../services/settings_provider.dart';
import '../core/shell_tab.dart';
import '../services/language_service.dart';
import '../theme/tokens.dart';
import 'automations/automations_hub.dart';
import 'chat_screen.dart';
import 'home/home_screen.dart';
import 'more/more_screen.dart';
import 'space/space_hub.dart';

/// Post-pairing home: five hubs on a bottom tab bar, the same grouping as the
/// desktop rail — Trang chủ · Chat · Space · Tự động · Thêm. Every other
/// screen is pushed from a hub.
///
/// Kept a plain [StatefulWidget]; the Riverpod-dependent settings wiring lives
/// in the nested [_SyncSettingsGate] so this widget's element type never has to
/// change (which would otherwise break hot reload).
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  @override
  void initState() {
    super.initState();
    // Bring up the shared relay + notifications as soon as the shell mounts.
    RelayManager().ensureStarted();
    NotificationService().init();
  }

  @override
  Widget build(BuildContext context) => const _SyncSettingsGate();
}

/// Watches the notification / background-sync settings and (re)configures the
/// [BackgroundSyncService] on every change. Renders the chat surface.
class _SyncSettingsGate extends ConsumerWidget {
  const _SyncSettingsGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // configure() is idempotent — a no-op unless a value actually changed — so
    // driving it from build (which re-runs on any setting change) is safe.
    BackgroundSyncService().configure(
      enabled: ref.watch(backgroundSyncEnabledProvider),
      intervalMinutes: ref.watch(syncIntervalProvider),
      notify: ref.watch(notificationsEnabledProvider),
    );
    return const _TabbedShell();
  }
}

class _TabbedShell extends ConsumerWidget {
  const _TabbedShell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final tab = ref.watch(shellTabProvider);
    // Chat stays mounted (offstage) so its relay listeners, history and
    // pending requests survive tab switches. The other hubs mount only while
    // shown, so screens that poll (dispatch, background tasks) stop polling.
    final Widget? other = switch (tab) {
      ShellTab.home => const HomeScreen(),
      ShellTab.space => const SpaceHub(),
      ShellTab.automations => const AutomationsHub(),
      ShellTab.more => const MoreScreen(),
      ShellTab.chat => null,
    };
    return Scaffold(
      backgroundColor: c.bg,
      body: Stack(children: [
        Offstage(
          offstage: tab != ShellTab.chat,
          child: TickerMode(
              enabled: tab == ShellTab.chat, child: const ChatScreen()),
        ),
        ?other,
      ]),
      bottomNavigationBar: ShellTabBar(
        current: tab,
        onSelect: (t) => ref.read(shellTabProvider.notifier).state = t,
      ),
    );
  }
}

class ShellTabBar extends StatelessWidget {
  const ShellTabBar({super.key, required this.current, required this.onSelect});
  final ShellTab current;
  final ValueChanged<ShellTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = <(ShellTab, IconData, IconData, String)>[
      (ShellTab.home, Icons.home_outlined, Icons.home_rounded,
          tr('Trang chủ', 'Home')),
      (ShellTab.chat, Icons.chat_bubble_outline, Icons.chat_bubble,
          tr('Chat', 'Chat')),
      (ShellTab.space, Icons.grid_view_outlined, Icons.grid_view_rounded,
          tr('Space', 'Space')),
      (ShellTab.automations, Icons.bolt_outlined, Icons.bolt,
          tr('Tự động', 'Automations')),
      (ShellTab.more, Icons.more_horiz, Icons.more_horiz, tr('Thêm', 'More')),
    ];
    return Container(
      decoration: BoxDecoration(
        color: c.sidebar,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(children: [
            for (final it in items)
              Expanded(
                child: Semantics(
                  selected: it.$1 == current,
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => onSelect(it.$1),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 50),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(it.$1 == current ? it.$3 : it.$2,
                              size: 22,
                              color: it.$1 == current
                                  ? c.accent
                                  : c.textMuted),
                          const SizedBox(height: 3),
                          Text(it.$4,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 10.5,
                                  color: it.$1 == current
                                      ? c.accent
                                      : c.textMuted,
                                  fontWeight: it.$1 == current
                                      ? FontWeight.w600
                                      : FontWeight.w400)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
