import 'package:flutter/material.dart';

import '../../services/relay_manager.dart';
import '../../theme/tokens.dart';
import '../states.dart';
import 'sc_widgets.dart';

/// One section of a [HubScaffold]: a segment label and the screen it shows.
class HubSegment {
  const HubSegment(this.label, this.builder);
  final String label;
  final WidgetBuilder builder;
}

/// A bottom-tab hub: big title, a segmented control, and the selected
/// section's existing screen underneath. Only the selected section is
/// mounted, so a section that polls stops when another is picked.
class HubScaffold extends StatefulWidget {
  const HubScaffold({super.key, required this.title, required this.segments});
  final String title;
  final List<HubSegment> segments;

  @override
  State<HubScaffold> createState() => _HubScaffoldState();
}

class _HubScaffoldState extends State<HubScaffold> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final seg = widget.segments[_index];
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          ScHubHeader(
            title: widget.title,
            actions: [
              AnimatedBuilder(
                animation: RelayManager(),
                builder: (_, _) =>
                    ConnectionDot(connected: RelayManager().connected),
              ),
              const SizedBox(width: 6),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: ScSegmented(
              labels: [for (final s in widget.segments) s.label],
              index: _index,
              onChanged: (i) => setState(() => _index = i),
            ),
          ),
          Expanded(
            child: HubEmbed(
              child: KeyedSubtree(key: ValueKey(seg.label), child: seg.builder(context)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Marks a screen as shown inside a [HubScaffold], so it drops its own title
/// bar (the hub already shows the title) and keeps only its actions.
class HubEmbed extends InheritedWidget {
  const HubEmbed({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HubEmbed>() != null;

  @override
  bool updateShouldNotify(HubEmbed oldWidget) => false;
}

/// The app bar a screen that can live in a hub should use. Standalone it is a
/// normal [AppBar]. Inside a hub it keeps only [actions] and [bottom] in a
/// short bar, or nothing at all when it has neither.
PreferredSizeWidget? hubAwareAppBar(
  BuildContext context, {
  required Widget title,
  List<Widget> actions = const [],
  PreferredSizeWidget? bottom,
}) {
  final c = context.colors;
  if (!HubEmbed.of(context)) {
    return AppBar(
      backgroundColor: c.bg,
      elevation: 0,
      title: title,
      actions: actions,
      bottom: bottom,
    );
  }
  if (actions.isEmpty && bottom == null) return null;
  return AppBar(
    backgroundColor: c.bg,
    elevation: 0,
    automaticallyImplyLeading: false,
    toolbarHeight: actions.isEmpty ? 0 : 44,
    primary: false,
    actions: actions,
    bottom: bottom,
  );
}
