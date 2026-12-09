import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:senclaw_connect/services/chat_api.dart';
import 'package:senclaw_connect/services/tool_activity.dart';

ToolStep step(String name,
        {Object? content, bool ok = true, String title = '', String description = ''}) =>
    ToolStep.fromEvent({
      'toolName': name,
      'title': title,
      'description': description,
      'ok': ok,
      // The daemon sends content JSON-encoded.
      'content': content == null ? null : jsonEncode(content),
    });

void main() {
  const diff = '--- a/x.dart\n+++ b/x.dart\n@@ -1,2 +1,3 @@\n a\n-b\n+c\n+d';

  test('content arrives as a JSON string and is decoded', () {
    final t = step('Edit', content: {'path': 'lib/x.dart', 'diff': diff});
    expect(t.contentMap?['path'], 'lib/x.dart');
    expect(decodeToolContent('plain output'), 'plain output');
    expect(decodeToolContent('{}'), isNull);
  });

  test('a file edit is named by its file and counts its lines', () {
    final t = step('Edit', content: {'path': 'lib/screens/x.dart', 'diff': diff});
    final f = fileStepOf(t)!;
    expect(f.name, 'x.dart');
    expect(f.dir, 'lib/screens');
    expect(f.stats, (plus: 2, minus: 1));
    // A refused call has no payload; its title still names the file.
    expect(fileStepOf(step('Read', ok: false, title: 'Read a/b.rs'))!.name, 'b.rs');
  });

  test('a group is counted by kind, failures said in words', () {
    final steps = [
      step('Read', content: {'path': 'a.dart'}),
      step('Edit', content: {'path': 'a.dart', 'diff': diff}),
      step('Bash', ok: false, content: {'command': 'flutter test'}),
      step('Bash'),
      step('mcp__wiki__search'),
    ];
    expect(toolGroupSummary(steps),
        'Đọc 1 tệp, sửa 1 tệp, chạy 2 lệnh (1 lỗi), dùng 1 công cụ');
    expect(toolGroupStats(steps), (plus: 2, minus: 1));
    // A failed edit's lines did not land, so they are not counted.
    expect(toolGroupStats([step('Edit', ok: false, content: {'diff': diff})]),
        isNull);
  });

  test("the model's own description is the headline", () {
    expect(stepHeadline(step('Bash', description: 'Chạy test')), 'Chạy test');
    expect(stepHeadline(step('Bash', title: 'ls -la')), 'Chạy lệnh · ls -la');
    expect(stepHeadline(step('mcp__x__browser_search', title: 'Tìm giá vàng')),
        'Tìm giá vàng');
  });

  test('a command shows with its output', () {
    final t = step('Bash', content: {'command': 'ls', 'stdout': 'a\nb'});
    expect(toolDetailText(t), '\$ ls\na\nb');
  });

  test('TodoWrite gives the todo list and the one being worked on', () {
    final t = step('TodoWrite', content: [
      {'content': 'Đọc API', 'status': 'completed'},
      {'content': 'Sửa test', 'activeForm': 'Đang sửa test', 'status': 'in_progress'},
      {'content': 'Build', 'status': 'pending'},
      {'content': '  '},
    ]);
    final todos = todosFromStep(t)!;
    expect(todos.length, 3);
    final cur = currentTodo(todos)!;
    expect(cur.$1, 2);
    expect(cur.$2.label, 'Đang sửa test');
    expect(todosFromStep(step('Bash')), isNull);
    expect(
        currentTodo(const [AgentTodo(content: 'x', status: 'completed')]), isNull);
  });

  test('reasoning is split out wherever it sits, as on desktop', () {
    expect(splitReasoning('<think>a</think>Trả lời'),
        (reasoning: 'a', body: 'Trả lời'));
    // In the middle: it used to stay in the answer as raw text.
    expect(splitReasoning('Mở đầu <think>giữa</think> phần sau'),
        (reasoning: 'giữa', body: 'Mở đầu\n\nphần sau'));
    // Still streaming: no closer yet.
    expect(splitReasoning('<think>đang nghĩ dở'),
        (reasoning: 'đang nghĩ dở', body: ''));
    // The opener was lost: the text began inside reasoning.
    expect(splitReasoning('nghĩ</think>Câu trả lời'),
        (reasoning: 'nghĩ', body: 'Câu trả lời'));
    expect(
        splitReasoning(
            '<thinking>x</thinking>A<redacted_reasoning>y</redacted_reasoning>B'),
        (reasoning: 'x\n\ny', body: 'A\n\nB'));
    expect(splitReasoning('Không có think'),
        (reasoning: '', body: 'Không có think'));
  });

  test('a history tool row becomes a step and survives the cache', () {
    final r = ChatHistoryEntry.fromJson({
      'id': 'tool-7',
      'role': 'tool',
      'ts': 1700000000000,
      'toolName': 'Bash',
      'title': 'flutter test',
      'summary': '',
      'description': '',
      'content': {'command': 'flutter test', 'output': 'ok'},
      'ok': true,
    });
    expect(r.role, 'tool');
    expect(r.isBotReply, isFalse); // never notified as an agent reply
    expect(r.step!.name, 'Bash');
    expect(r.step!.title, 'flutter test');
    // The cache keeps the row's JSON as content and rebuilds the same step.
    final again = ChatHistoryEntry.stepOf('tool', r.content)!;
    expect(again.title, 'flutter test');
    expect(again.contentMap?['command'], 'flutter test');
    expect(ChatHistoryEntry.stepOf('agent', r.content), isNull);
    expect(ChatHistoryEntry.stepOf('tool', 'not json'), isNull);
    // Message rows keep their old shape.
    final m = ChatHistoryEntry.fromJson({'id': 'm', 'role': 'agent', 'content': 'hi'});
    expect((m.role, m.step), ('agent', null));
  });
}
