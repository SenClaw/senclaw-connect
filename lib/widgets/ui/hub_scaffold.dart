import 'package:flutter/material.dart';

import '../../services/language_service.dart';
import '../../theme/tokens.dart';
import 'sc_widgets.dart';

/// One section of a [HubScaffold]: a segment label, the screen it shows and
/// the label of its create button in the hub header ("+ Tạo" by default).
class HubSegment {
  const HubSegment(this.label, this.builder, {this.createLabel, this.count});
  final String label;
  final WidgetBuilder builder;
  final String? createLabel;

  /// How many items the section holds, shown after its label ("Lịch trình
  /// 5"). Loaded once when the hub opens; null or a failure shows none.
  final Future<int?> Function()? count;
}

/// Holds the create action the shown section offers, so the hub header can
/// draw it as the design's "+ Tạo" button.
class HubController {
  final ValueNotifier<VoidCallback?> create = ValueNotifier(null);

  /// Called by a section on every build; applied after the frame so the
  /// header rebuilds without rebuilding the section.
  void offer(BuildContext context, VoidCallback? action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted && create.value != action) create.value = action;
    });
  }

  void dispose() => create.dispose();
}

/// A bottom-tab hub: big title with the section's create button, a segmented
/// control (or chips), and the selected section's existing screen
/// underneath. Only the selected section is mounted, so a section that polls
/// stops when another is picked.
class HubScaffold extends StatefulWidget {
  const HubScaffold({
    super.key,
    required this.title,
    required this.segments,
    this.chips = false,
  });
  final String title;
  final List<HubSegment> segments;

  /// Pick sections with a row of chips instead of a segmented control.
  final bool chips;

  @override
  State<HubScaffold> createState() => _HubScaffoldState();
}

class _HubScaffoldState extends State<HubScaffold> {
  int _index = 0;
  final _hub = HubController();
  final Map<int, int> _counts = {};

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < widget.segments.length; i++) {
      final f = widget.segments[i].count;
      if (f == null) continue;
      f().then((n) {
        if (mounted && n != null) setState(() => _counts[i] = n);
      }).catchError((_) {});
    }
  }

  @override
  void dispose() {
    _hub.dispose();
    super.dispose();
  }

  void _pick(int i) {
    if (i == _index) return;
    _hub.create.value = null;
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final seg = widget.segments[_index];
    final labels = [
      for (var i = 0; i < widget.segments.length; i++)
        _counts[i] == null
            ? widget.segments[i].label
            : '${widget.segments[i].label} ${_counts[i]}',
    ];
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          ScHubHeader(
            title: widget.title,
            actions: [
              ValueListenableBuilder<VoidCallback?>(
                valueListenable: _hub.create,
                builder: (_, action, _) => action == null
                    ? const SizedBox(height: 36)
                    : ScHeaderButton(
                        label: seg.createLabel ?? tr('+ Tạo', '+ New'),
                        onPressed: action,
                      ),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(widget.chips ? 0 : 16, 0,
                widget.chips ? 0 : 16, 8),
            child: widget.chips
                ? ScChipBar(labels: labels, index: _index, onChanged: _pick)
                : ScSegmented(labels: labels, index: _index, onChanged: _pick),
          ),
          Expanded(
            child: HubEmbed(
              controller: _hub,
              child: KeyedSubtree(
                  key: ValueKey(_index), child: seg.builder(context)),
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
  const HubEmbed({super.key, required this.controller, required super.child});
  final HubController controller;

  static bool of(BuildContext context) => controllerOf(context) != null;

  static HubController? controllerOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HubEmbed>()?.controller;

  @override
  bool updateShouldNotify(HubEmbed oldWidget) =>
      controller != oldWidget.controller;
}

/// A screen's create button. Standalone it is a FAB; inside a hub the action
/// goes to the hub header instead and this returns null.
Widget? hubCreateFab(
  BuildContext context, {
  required VoidCallback? onPressed,
  IconData icon = Icons.add,
  String? tooltip,
  Object? heroTag,
}) {
  final hub = HubEmbed.controllerOf(context);
  if (hub != null) {
    hub.offer(context, onPressed);
    return null;
  }
  if (onPressed == null) return null;
  return FloatingActionButton(
    heroTag: heroTag,
    tooltip: tooltip,
    onPressed: onPressed,
    backgroundColor: context.colors.accent,
    foregroundColor: const Color(0xFF0A0A17),
    child: Icon(icon),
  );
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
