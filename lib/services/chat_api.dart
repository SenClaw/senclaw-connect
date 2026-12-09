import 'dart:convert';

import 'api_client.dart';
import 'tool_activity.dart';

/// One row of `GET /api/chat/history` — a server-authoritative message with
/// the daemon-parsed epoch-ms [ts] used as the incremental-sync cursor.
class ChatHistoryEntry {
  final String id;
  final String sender;
  final String content;
  final int ts;
  final bool isFromMe;
  final bool isBotReply;
  final String role; // 'user' | 'agent' | 'tool'

  /// For a `tool` row: the step, as a live `tool:execution` event carries it.
  final ToolStep? step;

  const ChatHistoryEntry({
    required this.id,
    required this.sender,
    required this.content,
    required this.ts,
    required this.isFromMe,
    required this.isBotReply,
    required this.role,
    this.step,
  });

  /// A tool row is cached as its JSON, so the cache needs no step columns.
  static String encodeTool(Map<String, dynamic> json) => jsonEncode(json);

  /// The step a cached or fetched tool row holds, or null if it is not one.
  static ToolStep? stepOf(String role, String content) {
    if (role != 'tool') return null;
    try {
      final m = jsonDecode(content);
      return m is Map ? ToolStep.fromEvent(m.cast<String, dynamic>()) : null;
    } catch (_) {
      return null;
    }
  }

  factory ChatHistoryEntry.fromJson(Map<String, dynamic> json) {
    final role = (json['role'] ?? '').toString();
    if (role == 'tool') {
      final content = encodeTool(json);
      return ChatHistoryEntry(
        id: (json['id'] ?? '').toString(),
        sender: '',
        content: content,
        ts: (json['ts'] as num?)?.toInt() ?? 0,
        isFromMe: false,
        isBotReply: false,
        role: 'tool',
        step: stepOf('tool', content),
      );
    }
    return ChatHistoryEntry(
      id: (json['id'] ?? '').toString(),
      sender: (json['sender'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
      ts: (json['ts'] as num?)?.toInt() ?? 0,
      isFromMe: json['isFromMe'] == true,
      isBotReply: json['isBotReply'] == true,
      role: role == 'agent' ? 'agent' : 'user',
    );
  }
}

/// Resolves pending agent interactions (tool-permission requests, ask-question
/// batches) over the relay tunnel — parity with the web WS `permission:response`
/// / `question:response` — plus the chat sync endpoints (delta history +
/// agent-state snapshot).
class ChatApi {
  final _api = ApiClient();

  /// Messages strictly newer than [afterTs] (epoch ms) for [jid], oldest →
  /// newest. Pass 0 for a full (capped) fetch. [includeTools] also returns
  /// the chat's tool steps as `tool` rows (a daemon that predates it returns
  /// messages only); leave it off where rows are read as messages.
  Future<List<ChatHistoryEntry>> fetchHistoryAfter(
    String jid,
    int afterTs, {
    int limit = 200,
    bool includeTools = false,
  }) async {
    final path = ApiClient.withQuery('/api/chat/history', {
      'jid': jid,
      'after_ts': afterTs,
      'limit': limit,
      if (includeTools) 'include_tools': 1,
    });
    final obj = await _api.getObject(path);
    return ((obj['messages'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => ChatHistoryEntry.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  /// Authoritative per-group agent states (`jid → 'processing' | 'idle' | …`).
  /// Called on relay (re)connect to reconcile a possibly-stale typing
  /// indicator whose `agent:state` events were lost while the socket was down.
  Future<Map<String, String>> fetchAgentStates() async {
    final obj = await _api.getObject('/api/chat/states');
    final states = obj['states'];
    if (states is! Map) return const {};
    return states.map((k, v) => MapEntry(k.toString(), (v ?? '').toString()));
  }

  /// Send [text] into someone else's chat (a web or desktop session) — the
  /// level must allow writing into every chat.
  Future<void> sendToChat(String jid, String text) => _api.post(
      '/api/chats/${Uri.encodeComponent(jid)}/message',
      body: {'text': text});

  /// Tell the daemon which other chat this device has open, so its live
  /// events (tool steps, replies) reach the phone; null when it closes.
  Future<void> watchChat(String? jid) =>
      _api.post('/api/relay/watch', body: {'jid': jid});

  Future<void> respondPermission(String requestId, String optionKey) =>
      _api.post('/api/chat/permission/respond',
          body: {'requestId': requestId, 'optionKey': optionKey});

  /// [answers] is `{ "<questionIndex>": optionIndex | [optionIndex, …] }`.
  Future<void> respondQuestion(
    String requestId,
    Map<String, dynamic> answers, {
    Map<String, dynamic>? otherTexts,
  }) =>
      _api.post('/api/chat/question/respond', body: {
        'requestId': requestId,
        'answers': answers,
        'otherTexts': ?otherTexts,
      });

  /// [values] is keyed by form field `key`; [submitted] = false = user skipped.
  Future<void> respondForm(
    String requestId,
    Map<String, dynamic> values, {
    bool submitted = true,
  }) =>
      _api.post('/api/chat/form/respond', body: {
        'requestId': requestId,
        'values': values,
        'submitted': submitted,
      });

  /// [selected] = 'startEditing' | 'clearContextAndStart' | 'cancelled'.
  Future<void> respondPlan(
    String groupJid,
    String agentId,
    String selected,
  ) =>
      _api.post('/api/chat/plan/respond', body: {
        'groupJid': groupJid,
        'agentId': agentId,
        'selected': selected,
      });
}
