import 'package:flutter/material.dart';
import '../../services/language_service.dart';
import '../../services/tool_activity.dart';
import '../../theme/tokens.dart';
import '../markdown_text.dart';

/// What the agent did around its replies — its reasoning, its tool calls and
/// its todo list — drawn as the desktop app draws them: a quiet line that
/// opens into a rounded box.

/// The muted line that opens something: words, figures after them, a caret.
class QuietHeader extends StatelessWidget {
  const QuietHeader({
    super.key,
    required this.label,
    required this.open,
    required this.onTap,
    this.leading,
    this.trailing = const [],
  });
  final String label;
  final bool open;
  final VoidCallback onTap;
  final Widget? leading;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 32),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.textSecondary, fontSize: 13.5),
              ),
            ),
            ...trailing,
            Icon(
              open ? Icons.arrow_drop_down : Icons.arrow_right,
              size: 18,
              color: c.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// The rounded box a [QuietHeader] opens into.
class QuietBox extends StatelessWidget {
  const QuietBox({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }
}

Widget _stats(DiffStats s, {double size = 12.5}) => Text.rich(
  TextSpan(
    children: [
      TextSpan(
        text: '+${s.plus}',
        style: const TextStyle(color: AppTokens.success),
      ),
      const TextSpan(text: ' '),
      TextSpan(
        text: '−${s.minus}',
        style: const TextStyle(color: AppTokens.danger),
      ),
    ],
  ),
  maxLines: 1,
  style: TextStyle(fontFamily: AppTokens.fontMono, fontSize: size),
);

/// A small accent pill: "Todo 2/5".
class TodoPill extends StatelessWidget {
  const TodoPill(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: c.accentSoft,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: c.accent,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ── Reasoning ────────────────────────────────────────────────────────────────

/// The model's reasoning: "think" behind a bulb, opening into italic markdown.
/// While it is the line being written now, it also says which todo it serves.
class ThinkLine extends StatefulWidget {
  const ThinkLine({super.key, required this.text, this.liveTodo});
  final String text;

  /// "Todo 3/5 · Sửa test" on the live line; null on a finished one.
  final String? liveTodo;

  @override
  State<ThinkLine> createState() => _ThinkLineState();
}

class _ThinkLineState extends State<ThinkLine> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Full width and left-aligned whatever holds it: a closed line is only
    // as wide as its words, and a centring parent would float it mid-screen.
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          QuietHeader(
            label: tr('think', 'think'),
            open: _open,
            onTap: () => setState(() => _open = !_open),
            leading: Icon(Icons.lightbulb, size: 14, color: c.accent),
            trailing: [
              if (widget.liveTodo != null) ...[
                const SizedBox(width: 8),
                Flexible(child: TodoPill(widget.liveTodo!)),
              ],
            ],
          ),
          if (_open)
            QuietBox(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: MarkdownText(
                  widget.text,
                  color: c.textSecondary,
                  fontSize: 13,
                  italic: true,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Tool calls ───────────────────────────────────────────────────────────────

/// Consecutive tool calls as one line — what they did, counted by kind, and
/// the lines they changed — opening into one row per step.
class ToolGroupCard extends StatefulWidget {
  const ToolGroupCard({super.key, required this.steps});
  final List<ToolStep> steps;

  @override
  State<ToolGroupCard> createState() => _ToolGroupCardState();
}

class _ToolGroupCardState extends State<ToolGroupCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final stats = toolGroupStats(widget.steps);
    // Full width and left-aligned whatever holds it: a closed line is only
    // as wide as its words, and a centring parent would float it mid-screen.
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // No status icon: a failure is said in words ("1 lỗi") and marked
          // again on the step that failed.
          QuietHeader(
            label: toolGroupSummary(widget.steps),
            open: _open,
            onTap: () => setState(() => _open = !_open),
            trailing: [
              if (stats != null) ...[const SizedBox(width: 8), _stats(stats)],
            ],
          ),
          if (_open)
            QuietBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < widget.steps.length; i++)
                    _StepRow(step: widget.steps[i], first: i == 0),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One step: a line saying what it was for, and its diff or output one tap
/// away.
class _StepRow extends StatefulWidget {
  const _StepRow({required this.step, required this.first});
  final ToolStep step;
  final bool first;

  @override
  State<_StepRow> createState() => _StepRowState();
}

class _StepRowState extends State<_StepRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = widget.step;
    final file = fileStepOf(t);
    final diff = toolDiff(t);
    final detail = diff == null ? toolDetailText(t) : '';
    final hasDetail = diff != null || detail.isNotEmpty;
    final style = TextStyle(color: c.textSecondary, fontSize: 13);
    return Container(
      decoration: BoxDecoration(
        border: widget.first ? null : Border(top: BorderSide(color: c.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: hasDetail ? () => setState(() => _open = !_open) : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        file == null
                            ? TextSpan(text: stepHeadline(t))
                            : TextSpan(
                                children: [
                                  TextSpan(text: '${file.verb}  '),
                                  TextSpan(
                                    text: file.name,
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontFamily: AppTokens.fontMono,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (file.range != null)
                                    TextSpan(
                                      text: ' ${file.range}',
                                      style: TextStyle(color: c.textMuted),
                                    ),
                                ],
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    ),
                    if (file?.stats != null) ...[
                      const SizedBox(width: 8),
                      _stats(file!.stats!, size: 12),
                    ],
                    if (!t.ok) ...[
                      const SizedBox(width: 8),
                      Text(
                        tr('Lỗi', 'Failed'),
                        style: style.copyWith(color: AppTokens.danger),
                      ),
                    ],
                    if (hasDetail)
                      Icon(
                        _open ? Icons.arrow_drop_down : Icons.arrow_right,
                        size: 18,
                        color: c.textMuted,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (_open && hasDetail)
            Container(
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              constraints: const BoxConstraints(maxHeight: 320),
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: c.border),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(10),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: diff != null
                      ? _DiffLines(lines: diff.lines, newFile: diff.newFile)
                      : SelectableText(
                          detail,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontFamily: AppTokens.fontMono,
                            fontSize: 11.5,
                            height: 1.5,
                            fontFeatures: AppTokens.monoFeatures,
                          ),
                        ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DiffLines extends StatelessWidget {
  const _DiffLines({required this.lines, required this.newFile});
  final List<String> lines;
  final bool newFile;

  static const _max = 400;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = lines.length > _max ? lines.sublist(0, _max) : lines;
    Color colorOf(String l) {
      if (newFile) return c.textPrimary;
      if (l.startsWith('+++') || l.startsWith('---') || l.startsWith('@@')) {
        return c.textMuted;
      }
      if (l.startsWith('+')) return AppTokens.success;
      if (l.startsWith('-')) return AppTokens.danger;
      return c.textMuted;
    }

    return SelectableText.rich(
      TextSpan(
        children: [
          for (final l in shown)
            TextSpan(
              text: '$l\n',
              style: TextStyle(color: colorOf(l)),
            ),
          if (lines.length > _max)
            TextSpan(
              text: tr(
                '… còn ${lines.length - _max} dòng',
                '… ${lines.length - _max} more lines',
              ),
              style: TextStyle(color: c.textMuted),
            ),
        ],
      ),
      style: const TextStyle(
        fontFamily: AppTokens.fontMono,
        fontSize: 11.5,
        height: 1.5,
        fontFeatures: AppTokens.monoFeatures,
      ),
    );
  }
}

// ── Todos ────────────────────────────────────────────────────────────────────

/// "Todo 2/5" plus what the agent is on, above the composer; opens into every
/// item. Hidden while there is no list.
class ChatTodoStrip extends StatefulWidget {
  const ChatTodoStrip({super.key, required this.todos});
  final List<AgentTodo> todos;

  @override
  State<ChatTodoStrip> createState() => _ChatTodoStripState();
}

class _ChatTodoStripState extends State<ChatTodoStrip> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final todos = widget.todos;
    if (todos.isEmpty) return const SizedBox.shrink();
    final done = todos.where((t) => t.phase == TodoPhase.done).length;
    final cur = currentTodo(todos);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('chat-todo-strip'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Icon(Icons.checklist, size: 15, color: c.accent),
                    const SizedBox(width: 8),
                    Text(
                      'Todo $done/${todos.length}',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cur == null
                            ? tr('Đã xong hết', 'All done')
                            : '${cur.$1}. ${cur.$2.label}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 48,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: done / todos.length,
                          minHeight: 4,
                          color: c.accent,
                          backgroundColor: c.border,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      _open ? Icons.expand_more : Icons.expand_less,
                      size: 16,
                      color: c.textMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_open) ...[
            Container(height: 1, color: c.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < todos.length; i++)
                    _TodoLine(index: i + 1, todo: todos[i]),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TodoLine extends StatelessWidget {
  const _TodoLine({required this.index, required this.todo});
  final int index;
  final AgentTodo todo;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final phase = todo.phase;
    final (icon, color) = switch (phase) {
      TodoPhase.done => (Icons.check_circle, AppTokens.success),
      TodoPhase.running => (Icons.play_circle_fill, c.accent),
      TodoPhase.waiting => (Icons.radio_button_unchecked, c.textMuted),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 14, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$index. ${todo.label}',
              style: TextStyle(
                color: phase == TodoPhase.done ? c.textMuted : c.textPrimary,
                fontSize: 12.5,
                fontWeight: phase == TodoPhase.running
                    ? FontWeight.w600
                    : FontWeight.w400,
                decoration: phase == TodoPhase.done
                    ? TextDecoration.lineThrough
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
