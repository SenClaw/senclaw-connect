import 'dart:convert';

import 'language_service.dart';

/// One tool call the agent made, from a `tool:execution` event.
///
/// The desktop app renders the same event; the wording and counting here
/// follow it so a conversation reads alike on both.
class ToolStep {
  final String name;

  /// Display title: a command, a path, a query. Safe to show.
  final String title;

  /// For an MCP tool this is the raw result, so it is never a headline.
  final String summary;

  /// The model's own sentence for what the step is for (`Bash`, `Task`).
  final String description;
  final bool ok;

  /// The tool's structured result: a map (Write/Edit `{path, diff, …}`), a
  /// list (TodoWrite's items), a string, or null.
  final Object? content;

  const ToolStep({
    required this.name,
    this.title = '',
    this.summary = '',
    this.description = '',
    this.ok = true,
    this.content,
  });

  /// From the event's data. The daemon sends `content` JSON-encoded as a
  /// string; it is decoded here so callers see the map or list.
  factory ToolStep.fromEvent(Map<String, dynamic> m) => ToolStep(
        name: '${m['toolName'] ?? 'tool'}',
        title: '${m['title'] ?? ''}',
        summary: '${m['summary'] ?? ''}',
        description: '${m['description'] ?? ''}',
        ok: m['ok'] as bool? ?? true,
        content: decodeToolContent(m['content']),
      );

  Map<String, dynamic>? get contentMap {
    final c = content;
    return c is Map ? c.cast<String, dynamic>() : null;
  }

  /// The tool's own name, without an `mcp__server__` prefix.
  String get bareName => name.contains('__') ? name.split('__').last : name;
}

/// A JSON-encoded string becomes what it encodes; anything else is kept.
Object? decodeToolContent(Object? raw) {
  if (raw is! String) return raw;
  final t = raw.trim();
  if (t.isEmpty || t == '{}' || t == 'null') return null;
  if (t.startsWith('{') || t.startsWith('[') || t.startsWith('"')) {
    try {
      return jsonDecode(t);
    } catch (_) {/* not JSON after all: keep the text */}
  }
  return raw;
}

enum _Kind { read, edit, write, command, other }

_Kind _kindOf(ToolStep t) {
  switch (t.bareName) {
    case 'Read':
    case 'read_file':
      return _Kind.read;
    case 'Edit':
    case 'NotebookEdit':
    case 'edit_file':
      return _Kind.edit;
    case 'Write':
    case 'write_file':
      return _Kind.write;
    case 'Bash':
    case 'bash':
      return _Kind.command;
  }
  return _Kind.other;
}

/// What kind of thing a tool did, as a short phrase; null for a tool with no
/// phrase of its own (its title says more).
String? toolVerb(ToolStep t) {
  switch (t.bareName) {
    case 'Read':
    case 'read_file':
      return tr('Đọc tệp', 'Read a file');
    case 'Write':
    case 'write_file':
      return tr('Tạo tệp', 'Created a file');
    case 'Edit':
    case 'NotebookEdit':
    case 'edit_file':
      return tr('Sửa tệp', 'Edited a file');
    case 'Bash':
    case 'bash':
      return tr('Chạy lệnh', 'Ran a command');
    case 'Glob':
      return tr('Tìm tệp', 'Searched files');
    case 'Grep':
      return tr('Tìm nội dung', 'Searched content');
    case 'WebFetch':
      return tr('Mở một URL', 'Fetched a URL');
    case 'WebSearch':
      return tr('Tìm trên web', 'Searched the web');
    case 'ToolSearch':
      return tr('Tìm công cụ', 'Discovered a tool');
    case 'Skill':
      return tr('Dùng skill', 'Invoked a skill');
    case 'Task':
      return tr('Giao cho subagent', 'Spawned a subagent');
    case 'TodoWrite':
      return tr('Cập nhật todo', 'Updated the todo list');
  }
  if (t.name.startsWith('mcp__browser')) {
    return tr('Thao tác trình duyệt', 'Browser action');
  }
  if (t.name.contains('memory')) return tr('Tra bộ nhớ', 'Memory lookup');
  if (t.name.contains('wiki')) return tr('Thao tác wiki', 'Wiki action');
  return null;
}

String _oneLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

/// The one line that says what a step was for: the model's own sentence when
/// it wrote one, else the verb and what it acted on.
String stepHeadline(ToolStep t) {
  final own = t.description.trim();
  if (own.isNotEmpty) return own;
  final target = _oneLine(t.title);
  final verb = toolVerb(t);
  if (verb == null) {
    return target.isNotEmpty ? target : tr('Dùng công cụ', 'Used a tool');
  }
  // A title that is only the tool's name repeats the verb in another spelling.
  if (target.isEmpty || target == t.bareName || target == t.name) return verb;
  return '$verb · $target';
}

/// Lines added and removed by a file edit.
typedef DiffStats = ({int plus, int minus});

/// A file edit's change as diff lines (`+`, `-`, ` ` prefixes), or null when
/// the step carried none. [newFile] marks a preview of a new file's text.
({List<String> lines, DiffStats? stats, bool newFile})? toolDiff(ToolStep t) {
  final k = _kindOf(t);
  if (k != _Kind.edit && k != _Kind.write) return null;
  final c = t.contentMap;
  if (c == null) return null;
  final diff = c['diff'];
  if (diff is String && diff.isNotEmpty) {
    final lines = diff.split('\n');
    var plus = 0, minus = 0;
    for (final l in lines) {
      if (l.startsWith('+++') || l.startsWith('---')) continue;
      if (l.startsWith('+')) plus++;
      if (l.startsWith('-')) minus++;
    }
    return (lines: lines, stats: (plus: plus, minus: minus), newFile: false);
  }
  final oldStr = c['oldString'] ?? c['old_string'];
  final newStr = c['newString'] ?? c['new_string'] ?? c['content'];
  if (oldStr is! String && newStr is String) {
    return (lines: newStr.split('\n'), stats: null, newFile: true);
  }
  if (oldStr is String || newStr is String) {
    final o = (oldStr is String ? oldStr : '').split('\n');
    final n = (newStr is String ? newStr : '').split('\n');
    return (
      lines: [...o.map((l) => '-$l'), ...n.map((l) => '+$l')],
      stats: (plus: n.length, minus: o.length),
      newFile: false,
    );
  }
  return null;
}

DiffStats? _statsOf(ToolStep t) => t.ok ? toolDiff(t)?.stats : null;

/// A Write over a file that was there keeps or drops lines; a new file only
/// adds them.
bool _writeIsUpdate(ToolStep t) {
  final diff = t.contentMap?['diff'];
  if (diff is! String) return false;
  for (final l in diff.split('\n')) {
    if (l.startsWith('+++') || l.startsWith('---')) continue;
    if (l.startsWith('-') || l.startsWith(' ')) return true;
  }
  return false;
}

/// A file step taken apart so its row can name the file:
/// `Sửa  main.dart  +3 −1`.
class FileStep {
  final String verb;
  final String name;
  final String dir;

  /// "(10–40)" for a partial read.
  final String? range;
  final DiffStats? stats;
  const FileStep(
      {required this.verb,
      required this.name,
      required this.dir,
      this.range,
      this.stats});
}

FileStep? fileStepOf(ToolStep t) {
  final k = _kindOf(t);
  if (k != _Kind.read && k != _Kind.edit && k != _Kind.write) return null;
  final c = t.contentMap;
  var path =
      '${c?['path'] ?? c?['filePath'] ?? c?['file_path'] ?? c?['notebook_path'] ?? ''}';
  // A refused call has no payload, but its title still names the file.
  if (path.isEmpty) {
    final m = RegExp(r'^(?:Read|Write|Edit|NotebookEdit) (.+)$')
        .firstMatch(t.title.trim());
    if (m == null) return null;
    path = m.group(1)!;
  }
  final cut = path.lastIndexOf(RegExp(r'[/\\]'));
  final name = path.substring(cut + 1);
  if (name.isEmpty) return null;
  String? range;
  if (k == _Kind.read && c != null) {
    final s = c['lineStart'], e = c['lineEnd'], total = c['totalLines'];
    if (s is num && e is num) {
      final whole = s == 1 && total is num && e >= total;
      if (!whole) range = '(${s.toInt()}–${e.toInt()})';
    }
  }
  return FileStep(
    verb: switch (k) {
      _Kind.read => tr('Đọc', 'Read'),
      _Kind.edit => tr('Sửa', 'Edited'),
      _ => _writeIsUpdate(t) ? tr('Cập nhật', 'Updated') : tr('Tạo', 'Wrote'),
    },
    name: name,
    dir: cut > 0 ? path.substring(0, cut) : '',
    range: range,
    stats: k == _Kind.read ? null : _statsOf(t),
  );
}

/// The clause a step is counted under in a group's collapsed line.
_Kind _summaryKind(ToolStep t) {
  final k = _kindOf(t);
  if (k == _Kind.write && _writeIsUpdate(t)) return _Kind.edit;
  return k;
}

String _clause(_Kind k, int n) => switch (k) {
      _Kind.read => tr('Đọc $n tệp', n == 1 ? 'Read a file' : 'Read $n files'),
      _Kind.edit =>
        tr('Sửa $n tệp', n == 1 ? 'Edited a file' : 'Edited $n files'),
      _Kind.write =>
        tr('Tạo $n tệp', n == 1 ? 'Wrote a file' : 'Wrote $n files'),
      _Kind.command =>
        tr('Chạy $n lệnh', n == 1 ? 'Ran a command' : 'Ran $n commands'),
      _Kind.other =>
        tr('Dùng $n công cụ', n == 1 ? 'Used a tool' : 'Used $n tools'),
    };

/// What a group of steps did, counted by kind in the order it happened —
/// "Chạy 4 lệnh (1 lỗi), đọc 2 tệp". Tools with no kind of their own come
/// last. A lone step of no kind keeps its own headline instead.
String toolGroupSummary(List<ToolStep> steps) {
  if (steps.length == 1 && _summaryKind(steps.first) == _Kind.other) {
    return stepHeadline(steps.first);
  }
  final counts = <_Kind, int>{};
  final failed = <_Kind, int>{};
  for (final t in steps) {
    final k = _summaryKind(t);
    counts[k] = (counts[k] ?? 0) + 1;
    if (!t.ok) failed[k] = (failed[k] ?? 0) + 1;
  }
  final other = counts.remove(_Kind.other);
  final parts = <String>[];
  void add(_Kind k, int n) {
    final f = failed[k] ?? 0;
    var s = _clause(k, n);
    if (f > 0) s = '$s ${tr('($f lỗi)', '($f failed)')}';
    parts.add(parts.isEmpty ? s : s[0].toLowerCase() + s.substring(1));
  }

  counts.forEach(add);
  if (other != null) add(_Kind.other, other);
  return parts.join(', ');
}

/// Lines added and removed across a group's successful edits; null when none
/// carried a diff.
DiffStats? toolGroupStats(List<ToolStep> steps) {
  var plus = 0, minus = 0, any = false;
  for (final t in steps) {
    final s = _statsOf(t);
    if (s == null) continue;
    any = true;
    plus += s.plus;
    minus += s.minus;
  }
  return any ? (plus: plus, minus: minus) : null;
}

/// A step's result as text for its detail view: a command and its output, or
/// the payload as indented JSON. Capped, since a phone shows a few screens of
/// it at most.
String toolDetailText(ToolStep t, {int max = 6000}) {
  final c = t.content;
  String s;
  if (c == null) {
    s = t.summary;
  } else if (c is String) {
    s = c;
  } else if (c is Map) {
    final cmd = c['command'] ?? c['cmd'];
    final out = c['output'] ?? c['stdout'] ?? c['result'];
    final err = c['stderr'];
    if (cmd is String || out is String) {
      s = [
        if (cmd is String && cmd.isNotEmpty) '\$ $cmd',
        if (out is String && out.isNotEmpty) out,
        if (err is String && err.isNotEmpty) err,
      ].join('\n');
    } else {
      s = const JsonEncoder.withIndent('  ').convert(c);
    }
  } else {
    s = const JsonEncoder.withIndent('  ').convert(c);
  }
  s = s.trimRight();
  return s.length > max ? '${s.substring(0, max)}\n…' : s;
}

// ── Todos ──────────────────────────────────────────────────────────────────

enum TodoPhase { done, running, waiting }

class AgentTodo {
  final String content;
  final String activeForm;
  final String status;
  const AgentTodo(
      {required this.content, this.activeForm = '', this.status = 'pending'});

  TodoPhase get phase => switch (status) {
        'completed' => TodoPhase.done,
        'in_progress' => TodoPhase.running,
        _ => TodoPhase.waiting,
      };

  /// What it is doing while running, else what it is.
  String get label =>
      phase == TodoPhase.running && activeForm.isNotEmpty ? activeForm : content;
}

/// The todo list a TodoWrite step set, or null for any other step. The relay
/// carries no `agent:todos` (admin clients only), but TodoWrite returns the
/// whole list as its result, which is the same list.
List<AgentTodo>? todosFromStep(ToolStep t) {
  if (t.bareName != 'TodoWrite' || !t.ok) return null;
  var c = t.content;
  if (c is Map) c = c['todos'] ?? c['items'];
  if (c is! List) return null;
  return [
    for (final e in c.whereType<Map>())
      if ('${e['content'] ?? ''}'.trim().isNotEmpty)
        AgentTodo(
          content: '${e['content']}'.trim(),
          activeForm: '${e['activeForm'] ?? ''}'.trim(),
          status: '${e['status'] ?? 'pending'}',
        ),
  ];
}

/// The todo being worked on: the running one, else the first not done, with
/// its 1-based position. Null when all are done.
(int, AgentTodo)? currentTodo(List<AgentTodo> todos) {
  for (var i = 0; i < todos.length; i++) {
    if (todos[i].phase == TodoPhase.running) return (i + 1, todos[i]);
  }
  for (var i = 0; i < todos.length; i++) {
    if (todos[i].phase == TodoPhase.waiting) return (i + 1, todos[i]);
  }
  return null;
}

// ── Reasoning ──────────────────────────────────────────────────────────────

const _reasoningTags = 'think|thinking|redacted_reasoning|redacted_thinking';
final _reasoningOpen = RegExp('<(?:$_reasoningTags)\\b[^>]*>', caseSensitive: false);
final _reasoningClose = RegExp('</(?:$_reasoningTags)>', caseSensitive: false);
final _reasoningBlock = RegExp(
    '<(?:$_reasoningTags)\\b[^>]*>([\\s\\S]*?)(?:</(?:$_reasoningTags)>|\$)',
    caseSensitive: false);

String _stripReasoningTags(String s) =>
    s.replaceAll(_reasoningOpen, '').replaceAll(_reasoningClose, '').trim();

/// A reply's reasoning and its answer, apart — as the desktop app splits
/// them. Every block counts wherever it sits; an unterminated opener (still
/// streaming) runs to the end; a closer whose opener was lost means the text
/// began inside reasoning; stray tags are removed.
({String reasoning, String body}) splitReasoning(String text) {
  var norm = text;
  final firstOpen = _reasoningOpen.firstMatch(norm)?.start ?? -1;
  final firstClose = _reasoningClose.firstMatch(norm)?.start ?? -1;
  if (firstClose != -1 && (firstOpen == -1 || firstClose < firstOpen)) {
    norm = '<think>$norm';
  }
  if (!_reasoningOpen.hasMatch(norm)) return (reasoning: '', body: text.trim());
  final thinks = <String>[];
  final body = <String>[];
  var cursor = 0;
  for (final m in _reasoningBlock.allMatches(norm)) {
    if (m.start > cursor) body.add(norm.substring(cursor, m.start));
    thinks.add(m.group(1) ?? '');
    cursor = m.end;
  }
  if (cursor < norm.length) body.add(norm.substring(cursor));
  String join(List<String> xs) =>
      xs.map(_stripReasoningTags).where((s) => s.isNotEmpty).join('\n\n');
  return (reasoning: join(thinks), body: join(body));
}
