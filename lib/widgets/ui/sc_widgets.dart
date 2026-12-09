import 'package:flutter/material.dart';

import '../../services/language_service.dart';
import '../../theme/tokens.dart';

/// Mobile component kit, adapted from the desktop's `lib/widgets/ui/` so the
/// two clients share one look: pills, chips, segmented control, cards, list
/// groups and the hub header. Every screen uses these instead of drawing its
/// own chip or card.

/// Semantic color of a pill, dot or progress bar.
enum ScTone { ok, danger, warning, accent, purple, neutral }

extension ScToneColors on ScTone {
  Color fg(AppColors c) => switch (this) {
    ScTone.ok => AppTokens.success,
    ScTone.danger => AppTokens.danger,
    ScTone.warning => AppTokens.warning,
    ScTone.accent => c.accent,
    ScTone.purple => const Color(0xFFC9A3F2),
    ScTone.neutral => c.textSecondary,
  };

  Color bg(AppColors c) => switch (this) {
    ScTone.neutral => c.textPrimary.withValues(alpha: 0.08),
    _ => fg(c).withValues(alpha: 0.15),
  };
}

const List<String> _monoFallback = [
  'SF Mono',
  'Menlo',
  'Consolas',
  'Roboto Mono',
  'monospace',
];

/// Monospace text style (ids, paths, numbers, times).
TextStyle scMono({double size = 12, Color? color, FontWeight? weight}) =>
    TextStyle(
      fontFamily: AppTokens.fontMono,
      fontFamilyFallback: _monoFallback,
      fontSize: size,
      color: color,
      fontWeight: weight,
    );

/// Status pill: 22 high, fully rounded, soft tone background.
class ScPill extends StatelessWidget {
  const ScPill(
    this.label, {
    super.key,
    this.tone = ScTone.neutral,
    this.small = false,
  });
  final String label;
  final ScTone tone;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: small ? 18 : 22,
      padding: EdgeInsets.symmetric(horizontal: small ? 7 : 9),
      decoration: BoxDecoration(
        color: tone.bg(c),
        borderRadius: BorderRadius.circular(AppTokens.rFull),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: tone.fg(c),
          fontSize: small ? 10.5 : 11.5,
          height: 1.1,
        ),
      ),
    );
  }
}

/// 8px status dot.
class ScStatusDot extends StatelessWidget {
  const ScStatusDot({super.key, this.tone = ScTone.ok, this.size = 8});
  final ScTone tone;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: tone.fg(context.colors),
      shape: BoxShape.circle,
    ),
  );
}

/// Filter chip: 32 high, outlined, accent when selected.
class ScChip extends StatelessWidget {
  const ScChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.rFull),
        onTap: onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.accent.withValues(alpha: 0.16) : null,
            border: Border.all(
              color: selected
                  ? c.accent.withValues(alpha: 0.4)
                  : c.textPrimary.withValues(alpha: 0.14),
            ),
            borderRadius: BorderRadius.circular(AppTokens.rFull),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? c.accent : c.textSecondary,
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

/// A horizontally scrolling row of [ScChip]s, one selected.
class ScChipBar extends StatelessWidget {
  const ScChipBar({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 32,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: padding,
      itemCount: labels.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) => ScChip(
        label: labels[i],
        selected: i == index,
        onTap: () => onChanged(i),
      ),
    ),
  );
}

/// Segmented control: equal-width options in a rounded track.
class ScSegmented extends StatelessWidget {
  const ScSegmented({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.dense = false,
  });
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dense ? c.bg : c.surface,
        border: dense ? null : Border.all(color: c.border),
        borderRadius: BorderRadius.circular(dense ? 9 : 11),
      ),
      child: Row(
        mainAxisSize: dense ? MainAxisSize.min : MainAxisSize.max,
        children: [
          for (var i = 0; i < labels.length; i++)
            _wrap(
              Semantics(
                button: true,
                selected: i == index,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onChanged(i),
                  child: Container(
                    height: dense ? 30 : 36,
                    padding: EdgeInsets.symmetric(horizontal: dense ? 10 : 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == index
                          ? c.accent.withValues(alpha: 0.18)
                          : null,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: i == index ? c.accent : c.textSecondary,
                        fontSize: dense ? 12 : 13,
                        fontWeight: i == index
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _wrap(Widget w) => dense ? w : Expanded(child: w);
}

/// Surface card: 14 radius, hairline border; [borderColor] for attention.
class ScCard extends StatelessWidget {
  const ScCard({
    super.key,
    required this.child,
    this.onTap,
    this.borderColor,
    this.padding = const EdgeInsets.all(14),
  });
  final Widget child;
  final VoidCallback? onTap;
  final Color? borderColor;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppTokens.rCard);
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor ?? c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Uppercase group label (11 / 600, letter-spaced).
class ScGroupLabel extends StatelessWidget {
  const ScGroupLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, top: 6, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: TextStyle(
                color: c.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A rounded group of rows separated by hairlines (settings-style list).
class ScListGroup extends StatelessWidget {
  const ScListGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(
          Divider(
            height: 1,
            thickness: 1,
            color: c.textPrimary.withValues(alpha: 0.06),
          ),
        );
      }
      items.add(children[i]);
    }
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        side: BorderSide(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: items),
    );
  }
}

/// Tinted square icon used at the start of a list row.
class ScIconTile extends StatelessWidget {
  const ScIconTile(
    this.icon, {
    super.key,
    this.tone = ScTone.neutral,
    this.size = 30,
  });
  final IconData icon;
  final ScTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tone.bg(c),
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      child: Icon(icon, size: size * 0.55, color: tone.fg(c)),
    );
  }
}

/// One row of an [ScListGroup]: optional leading, title (+subtitle), value
/// text, trailing widget, chevron when tappable.
class ScRow extends StatelessWidget {
  const ScRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.value,
    this.trailing,
    this.onTap,
    this.titleColor,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: titleColor ?? c.textPrimary,
                        fontSize: 14,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: TextStyle(color: c.textMuted, fontSize: 12),
                      ),
                  ],
                ),
              ),
              if (value != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    value!,
                    style: TextStyle(color: c.textMuted, fontSize: 12.5),
                  ),
                ),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: trailing!,
                ),
              if (onTap != null && trailing == null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: c.textPrimary.withValues(alpha: 0.35),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Thin progress bar (5 high).
class ScProgress extends StatelessWidget {
  const ScProgress({super.key, required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: 5,
        backgroundColor: c.textPrimary.withValues(alpha: 0.08),
        valueColor: AlwaysStoppedAnimation(c.accent),
      ),
    );
  }
}

/// Large hub title row (20 / 700) with optional subtitle and actions, placed
/// at the top of a tab's body under the safe area.
class ScHubHeader extends StatelessWidget {
  const ScHubHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });
  final String title;
  final Widget? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
                ?subtitle,
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Compact primary action for a hub header ("+ Tạo").
class ScHeaderButton extends StatelessWidget {
  const ScHeaderButton({
    super.key,
    required this.label,
    required this.onPressed,
  });
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 36),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      textStyle: const TextStyle(fontFamily: AppTokens.fontSans, fontSize: 13, fontWeight: FontWeight.w600),
    ),
    onPressed: onPressed,
    child: Text(label),
  );
}

/// Shown while the hub is connected but no SenClaw daemon answers on the
/// channel, so screens say why they are empty instead of "nothing here".
class ScDaemonWaitNotice extends StatelessWidget {
  const ScDaemonWaitNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ScCard(
      borderColor: ScTone.warning.fg(c).withValues(alpha: 0.45),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ScTone.warning.fg(c),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(
                    'Đang chờ SenClaw trên kênh này',
                    'Waiting for SenClaw on this channel',
                  ),
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr(
                    'Hub đã kết nối nhưng SenClaw trên máy tính chưa trả lời. Mở SenClaw; nếu vừa tạo mã QR mới, khởi động lại SenClaw để nó nhận kênh này.',
                    'The hub is connected but SenClaw on your computer has not answered. Open SenClaw; if you just made a new QR code, restart SenClaw so it picks up this channel.',
                  ),
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
