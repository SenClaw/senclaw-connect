import 'dart:async';

import 'package:flutter/material.dart';

import '../models/api_models.dart';
import '../models/session_model.dart';
import '../services/chat_api.dart';
import '../services/language_service.dart';
import '../services/relay_manager.dart';
import '../services/tool_activity.dart';
import '../theme/tokens.dart';
import '../widgets/chat/agent_activity.dart';
import '../widgets/markdown_text.dart';
import '../widgets/ui/sc_widgets.dart';

/// Someone else's chat: a web or desktop session, another phone's or an
/// earlier pairing's, a Telegram chat. The daemon lists them (`readOnly`) when
/// the level may read every chat, and marks them `writable` when it may also
/// write into them.
///
/// The history comes from `GET /api/chat/history` with the tool steps, and is
/// drawn as the chat screen draws its own: reasoning as a quiet line above the
/// answer, consecutive tool calls as one card. While the screen is open the
/// daemon mirrors the chat's live events to this device
/// (`POST /api/relay/watch`), so a turn started on the desktop or from here
/// shows its steps and its streamed answer as it runs. The chat never becomes
/// this device's active session: a message goes in through
/// `POST /api/chats/:jid/message`, as the desktop composer would send it.
class OtherChatScreen extends StatefulWidget {
  final SessionInfo session;
  const OtherChatScreen({super.key, required this.session});

  @override
  State<OtherChatScreen> createState() => _OtherChatScreenState();
}

/// One line of the transcript: a message, or a tool step.
class _Row {
  final String id;
  final String role; // 'user' | 'agent' | 'tool'
  final String text;
  final ToolStep? step;
  final int ts;

  /// Shown from a live event and not yet in a fetched page.
  final bool live;

  const _Row(this.id, this.role, this.text, this.ts, {this.step, this.live = false});
}

class _OtherChatScreenState extends State<OtherChatScreen> {
  static const _page = 1000; // the daemon's cap per request

  final _api = ChatApi();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Row> _rows = [];
  final Set<String> _ids = {};
  final List<StreamSubscription> _subs = [];

  bool _loaded = false;
  Object? _error;
  int _cursor = 0;
  bool _syncing = false;
  bool _syncAgain = false;
  Timer? _syncDebounce;

  /// The answer streaming in (`agent:delta`), until its `agent:reply`.
  String _streaming = '';
  String _state = '';
  bool _sending = false;

  String get _jid => widget.session.jid;

  @override
  void initState() {
    super.initState();
    _attach();
    _loadAll();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _syncDebounce?.cancel();
    unawaited(_api.watchChat(null).catchError((_) {}));
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Listen to the relay and ask for this chat's events. Done again on each
  /// reconnect: the relay may be a new object, and the daemon forgets watches
  /// when it restarts.
  void _attach() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    final relay = RelayManager().relay;
    if (relay == null) return;
    _subs.add(relay.apiEvents.listen(_onEvent));
    _subs.add(relay.connectionUpdates.listen((connected) {
      if (!connected || !mounted) return;
      _attach();
      _scheduleSync(immediate: true);
    }));
    unawaited(_api.watchChat(_jid).catchError((_) {}));
  }

  Future<void> _loadAll() async {
    setState(() {
      _error = null;
      _loaded = false;
      _rows.clear();
      _ids.clear();
      _cursor = 0;
    });
    try {
      await _fetchSince();
      if (mounted) setState(() => _loaded = true);
      _scrollToEnd(animate: false);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// Every row newer than the cursor, page by page. Live rows shown before
  /// the fetch caught up are replaced by the stored ones.
  Future<void> _fetchSince() async {
    final fresh = <ChatHistoryEntry>[];
    var after = _cursor;
    while (true) {
      final page = await _api.fetchHistoryAfter(_jid, after,
          limit: _page, includeTools: true);
      fresh.addAll(page);
      if (page.length < _page) break;
      after = page.last.ts;
    }
    if (!mounted || fresh.isEmpty) return;
    setState(() {
      _rows.removeWhere((r) => r.live);
      for (final e in fresh) {
        if (e.id.isNotEmpty && !_ids.add(e.id)) continue;
        _rows.add(_Row(e.id, e.role, e.content, e.ts, step: e.step));
        if (e.ts > _cursor) _cursor = e.ts;
      }
      _rows.sort((a, b) => a.ts.compareTo(b.ts));
    });
  }

  void _scheduleSync({bool immediate = false}) {
    _syncDebounce?.cancel();
    _syncDebounce = Timer(
        immediate ? Duration.zero : const Duration(milliseconds: 600), _sync);
  }

  Future<void> _sync() async {
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    try {
      await _fetchSince();
      _followNewRow();
    } catch (_) {
      // The next event or reconnect tries again.
    } finally {
      _syncing = false;
      if (_syncAgain) {
        _syncAgain = false;
        _scheduleSync();
      }
    }
  }

  void _onEvent(ApiEvent event) {
    final data = event.data;
    if (!mounted || data is! Map) return;
    if ((data['groupJid'] ?? '').toString() != _jid) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    switch (event.topic) {
      case 'tool:execution':
        final step = ToolStep.fromEvent(data.cast<String, dynamic>());
        setState(() => _rows.add(_Row('', 'tool', '', now, step: step, live: true)));
        _followNewRow();
      case 'agent:delta':
        setState(() => _streaming += (data['delta'] ?? '').toString());
        _followNewRow();
      case 'agent:reply':
        setState(() {
          _streaming = '';
          _rows.add(_Row('', 'agent', (data['text'] ?? '').toString(), now, live: true));
        });
        _scheduleSync();
        _followNewRow();
      case 'incoming':
        _scheduleSync();
      case 'agent:state':
        setState(() => _state = (data['state'] ?? '').toString());
        if (_state != 'processing') _scheduleSync();
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _api.sendToChat(_jid, text);
      _input.clear();
      setState(() => _rows.add(_Row('', 'user', text,
          DateTime.now().millisecondsSinceEpoch, live: true)));
      _scheduleSync();
      _scrollToEnd();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(tr('Không gửi được: $e', 'Could not send: $e'))));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Scroll to the newest message. A jump (the first load) lands again at
  /// 120ms and 350ms, as on desktop: markdown, code and images size
  /// themselves after the first frame and would leave the view short of it.
  void _scrollToEnd({bool animate = true}) {
    void go(bool animate) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      animate
          ? _scroll.animateTo(end,
              duration: const Duration(milliseconds: 200), curve: Curves.easeOut)
          : _scroll.jumpTo(end);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      go(animate);
      if (animate) return;
      for (final ms in const [120, 350]) {
        Future.delayed(Duration(milliseconds: ms), () => go(false));
      }
    });
  }

  /// Follow what arrived (a step, streamed text, a synced row) only while the
  /// view is near the bottom; someone reading back up is left in place.
  void _followNewRow() {
    if (!_scroll.hasClients) return _scrollToEnd();
    final pos = _scroll.position;
    if (pos.maxScrollExtent - pos.pixels < 240) _scrollToEnd();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = widget.session;
    final busy = _state == 'processing' || _streaming.isNotEmpty;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(otherChatTitle(s))),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppTokens.s12),
              color: c.surfaceAlt,
              child: Text(
                '${otherChatSourceLabel(s.source)} · '
                '${s.writable ? tr('bạn có thể gửi tin vào chat này.', 'you can send messages here.') : tr('chỉ xem, không gửi tin vào chat này được.', 'read only, you cannot reply here.')}',
                style: TextStyle(color: c.textMuted, fontSize: 12.5),
              ),
            ),
            Expanded(child: _body(c, busy)),
            if (s.writable) _composer(c, busy),
          ],
        ),
      ),
    );
  }

  Widget _body(dynamic c, bool busy) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.s16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$_error', textAlign: TextAlign.center),
            const SizedBox(height: AppTokens.s12),
            TextButton(onPressed: _loadAll, child: Text(tr('Thử lại', 'Retry'))),
          ]),
        ),
      );
    }
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final items = groupChatRows(_rows, (r) => r.role == 'tool');
    if (items.isEmpty && !busy) {
      return Center(
        child: Text(tr('Chưa có tin nhắn nào.', 'No messages.'),
            style: TextStyle(color: c.textMuted)),
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(AppTokens.s12),
      itemCount: items.length + (busy ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == items.length) return _liveTail(c);
        final item = items[i];
        if (item is List<_Row>) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: ToolGroupCard(steps: [
              for (final r in item)
                if (r.step != null) r.step!,
            ]),
          );
        }
        final r = item as _Row;
        return r.role == 'user' ? _userBubble(c, r) : _agentBubble(c, r.text, r.ts);
      },
    );
  }

  /// The answer as it streams, or a "working" line before the first word.
  Widget _liveTail(dynamic c) {
    if (_streaming.isNotEmpty) return _agentBubble(c, _streaming, null);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        const SizedBox(
            width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(width: 8),
        Text(tr('Đang làm…', 'Working…'),
            style: TextStyle(color: c.textMuted, fontSize: 12.5)),
      ]),
    );
  }

  Widget _userBubble(dynamic c, _Row r) => Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints:
              BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: c.bubbleUser,
            border: Border.all(color: c.border),
            borderRadius: BorderRadius.circular(AppTokens.rLg),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            SelectableText(r.text,
                style: TextStyle(color: c.textPrimary, fontSize: 14)),
            const SizedBox(height: 4),
            Text(_when(r.ts), style: scMono(size: 10.5, color: c.textMuted)),
          ]),
        ),
      );

  /// Reasoning as a quiet line above the answer, never inside it — as the
  /// desktop and this app's own chat draw it.
  Widget _agentBubble(dynamic c, String text, int? ts) {
    final parts = splitReasoning(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (parts.reasoning.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: ThinkLine(text: parts.reasoning),
          ),
        if (parts.body.trim().isNotEmpty)
          Container(
            constraints:
                BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.9),
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: c.bubbleAgent,
              border: Border.all(color: c.border),
              borderRadius: BorderRadius.circular(AppTokens.rLg),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              MarkdownText(parts.body, color: c.textPrimary),
              if (ts != null) ...[
                const SizedBox(height: 4),
                Text(_when(ts), style: scMono(size: 10.5, color: c.textMuted)),
              ],
            ]),
          ),
      ],
    );
  }

  Widget _composer(dynamic c, bool busy) => Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _input,
              minLines: 1,
              maxLines: 5,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: tr('Gửi vào chat này…', 'Message this chat…'),
                border: InputBorder.none,
              ),
            ),
          ),
          IconButton(
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(Icons.send, color: c.accent),
          ),
        ]),
      );

  static String _when(int ts) {
    final w = DateTime.fromMillisecondsSinceEpoch(ts);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${w.day}/${w.month}/${w.year} ${two(w.hour)}:${two(w.minute)}';
  }
}

/// Consecutive tool rows become one list (one card); every other row stays
/// itself.
List<Object> groupChatRows<T extends Object>(List<T> rows, bool Function(T) isTool) {
  final out = <Object>[];
  List<T>? run;
  for (final r in rows) {
    if (isTool(r)) {
      (run ??= <T>[]).add(r);
    } else {
      if (run != null) {
        out.add(run);
        run = null;
      }
      out.add(r);
    }
  }
  if (run != null) out.add(run);
  return out;
}

/// The bucket label for a read-only chat's [source] (`app` | `web` | `channel`).
String otherChatSourceLabel(String source) => switch (source) {
      'web' => tr('Chat web & desktop', 'Web & desktop chats'),
      'channel' => tr('Telegram & kênh khác', 'Telegram & other channels'),
      'schedule' => tr('Chat của lịch trình', 'Schedule chat'),
      _ => tr('Điện thoại khác & lần ghép nối trước', 'Other phones & earlier pairings'),
    };

/// A read-only chat's title: its name, else where it came from.
String otherChatTitle(SessionInfo s) => s.name.isNotEmpty
    ? s.name
    : switch (s.source) {
        'web' => tr('Chat web', 'Web chat'),
        'channel' => tr('Chat kênh', 'Channel chat'),
        'schedule' => tr('Lịch trình', 'Schedule'),
        _ => tr('Chat cũ', 'Earlier chat'),
      };
