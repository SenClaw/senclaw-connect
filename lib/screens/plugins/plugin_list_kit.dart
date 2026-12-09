import 'package:flutter/material.dart';

import '../../services/language_service.dart';
import '../../theme/tokens.dart';
import '../../widgets/ui/sc_widgets.dart';

/// The pieces every Plugins tab shares, after the desktop's extension tabs:
/// a header with a search field, the tab's action and filter chips that
/// carry counts; then dense rows (mono name, one-line description, pills, a
/// small switch). Actions sit in the header, never in a floating button over
/// the last row.

/// True when every word of [query] appears in one of [fields] (case ignored).
bool pluginMatches(String query, Iterable<String> fields) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final hay = fields.join(' ').toLowerCase();
  return words.every(hay.contains);
}

/// A skill source as the desktop labels it: name and tone.
({String label, ScTone tone}) skillSourceLabel(String source) {
  if (source.startsWith('app:')) {
    return (label: 'App ${source.substring(4)}', tone: ScTone.purple);
  }
  return switch (source) {
    'bundled' => (label: tr('Có sẵn', 'Bundled'), tone: ScTone.accent),
    'clawhub-managed' => (label: 'ClawHub', tone: ScTone.ok),
    'global-compat' || 'global-sema' => (label: 'Global', tone: ScTone.neutral),
    'workspace' => (label: 'Workspace', tone: ScTone.warning),
    '' => (label: tr('Khác', 'Other'), tone: ScTone.neutral),
    _ => (label: source, tone: ScTone.neutral),
  };
}

/// Order of skill sources in the filter chips, the rest after it.
const skillSourceOrder = [
  'bundled',
  'clawhub-managed',
  'global-compat',
  'global-sema',
  'workspace',
];

/// One filter chip: its key (null = all), label and count.
typedef PluginFilter = ({String? key, String label, int count});

/// Search, the tab's main action and the filter chips.
class PluginTabHeader extends StatelessWidget {
  const PluginTabHeader({
    super.key,
    required this.hint,
    required this.onQuery,
    this.action,
    this.filters = const [],
    this.selected,
    this.onFilter,
  });

  final String hint;
  final ValueChanged<String> onQuery;

  /// The tab's action ("ClawHub", "Tạo", "Thêm"), shown beside the search.
  final Widget? action;
  final List<PluginFilter> filters;
  final String? selected;
  final ValueChanged<String?>? onFilter;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: TextField(
                      onChanged: onQuery,
                      style: TextStyle(color: c.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: hint,
                        prefixIcon: const Icon(Icons.search, size: 18),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                ),
                if (action != null) ...[const SizedBox(width: 8), action!],
              ],
            ),
          ),
          if (filters.length > 1) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: filters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final f = filters[i];
                  return ScChip(
                    label: '${f.label} ${f.count}',
                    selected: f.key == selected,
                    onTap: () => onFilter?.call(f.key),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The header's action button, sized to the search field.
class PluginHeaderAction extends StatelessWidget {
  const PluginHeaderAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });
  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 40),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      textStyle: const TextStyle(
        fontFamily: AppTokens.fontSans,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
    onPressed: onPressed,
    icon: Icon(icon, size: 18),
    label: Text(label),
  );
}

/// One dense row: mono name, a one-line description, pills, then the
/// trailing controls. A disabled item is dimmed.
class PluginRow extends StatelessWidget {
  const PluginRow({
    super.key,
    required this.name,
    this.description = '',
    this.leading,
    this.pills = const [],
    this.note,
    this.noteColor,
    this.trailing = const [],
    this.dimmed = false,
    this.onTap,
  });

  final String name;
  final String description;
  final Widget? leading;
  final List<Widget> pills;

  /// A line under the pills (an error, an override) in [noteColor].
  final String? note;
  final Color? noteColor;
  final List<Widget> trailing;
  final bool dimmed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 10)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: scMono(
                      size: 13.5,
                      weight: FontWeight.w600,
                      color: dimmed ? c.textMuted : c.textPrimary,
                    ),
                  ),
                  if (description.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ),
                  if (pills.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      // A pill centres its label, so in a Wrap it would take the whole
                      // line; IntrinsicWidth keeps it to its text.
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final p in pills) IntrinsicWidth(child: p),
                        ],
                      ),
                    ),
                  if (note != null && note!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        note!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: noteColor ?? c.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            ...trailing,
          ],
        ),
      ),
    );
  }
}

/// A row's switch at row size. The theme draws it (white thumb on the accent
/// track); tinting the thumb with the accent made it vanish into the track.
class PluginRowSwitch extends StatelessWidget {
  const PluginRowSwitch({super.key, required this.value, this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: SizedBox(
      width: 44,
      height: 28,
      child: FittedBox(
        child: Switch(value: value, onChanged: onChanged),
      ),
    ),
  );
}

/// A small icon button for a row (history, delete).
class PluginRowIcon extends StatelessWidget {
  const PluginRowIcon({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    icon: Icon(icon, size: 19, color: color ?? context.colors.textMuted),
    onPressed: onPressed,
  );
}

/// The list under a header: rows in one rounded group, the count above it,
/// and a "nothing matches" line when the search leaves no row.
class PluginList extends StatelessWidget {
  const PluginList({
    super.key,
    required this.rows,
    required this.onRefresh,
    this.emptyText,
  });
  final List<Widget> rows;
  final Future<void> Function() onRefresh;
  final String? emptyText;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: c.accent,
      backgroundColor: c.surface,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: rows.isEmpty
            ? [
                Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: Center(
                    child: Text(
                      emptyText ?? tr('Không có kết quả', 'Nothing matches'),
                      style: TextStyle(color: c.textMuted, fontSize: 13),
                    ),
                  ),
                ),
              ]
            : [ScListGroup(children: rows)],
      ),
    );
  }
}
