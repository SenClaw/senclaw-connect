import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The bottom-tab hubs of [MainShell], in bar order.
enum ShellTab { home, chat, space, automations, more }

/// Selected hub. Any screen can switch tabs (Home's "open chat", a "today"
/// row that opens Space) by writing here.
final shellTabProvider = StateProvider<ShellTab>((ref) => ShellTab.home);
