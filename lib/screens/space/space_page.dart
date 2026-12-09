import 'package:flutter/material.dart';
import '../../services/relay_manager.dart';
import '../../theme/tokens.dart';
import '../../widgets/states.dart';
import '../../widgets/ui/hub_scaffold.dart';

/// Shared chrome for a Space screen: titled AppBar + the feature body. Inside
/// a hub (Space / Tự động) the hub shows the title, so only the body renders.
/// Used by Notes/Schedules/Apps screens.
class SpacePage extends StatelessWidget {
  const SpacePage({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (HubEmbed.of(context)) return ColoredBox(color: c.bg, child: child);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Row(
          children: [
            Text(title, style: TextStyle(color: c.textPrimary)),
            const SizedBox(width: 8),
            AnimatedBuilder(
              animation: RelayManager(),
              builder: (_, _) =>
                  ConnectionDot(connected: RelayManager().connected),
            ),
          ],
        ),
      ),
      body: ColoredBox(color: c.bg, child: child),
    );
  }
}
