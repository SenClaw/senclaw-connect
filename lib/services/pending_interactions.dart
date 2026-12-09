import 'package:flutter/foundation.dart';

/// One unanswered permission or question request from the agent.
class PendingInteraction {
  /// 'permission' | 'question'.
  final String role;
  final String requestId;
  final Map<String, dynamic> data;
  final DateTime at;

  /// The session the request arrived in, when the chat knew it.
  final String? chatJid;

  const PendingInteraction({
    required this.role,
    required this.requestId,
    required this.data,
    required this.at,
    this.chatJid,
  });
}

/// App-wide list of requests that wait on the user, fed by the chat surface
/// (which owns the `permission:request` / `question:request` events) and read
/// by Home's "Cần bạn" section. Resolving from either place removes it here.
class PendingInteractions extends ChangeNotifier {
  PendingInteractions._();
  static final PendingInteractions instance = PendingInteractions._();

  final List<PendingInteraction> _items = [];

  List<PendingInteraction> get items => List.unmodifiable(_items);

  void add(String role, String requestId, Map<String, dynamic> data,
      {String? chatJid}) {
    if (role != 'permission' && role != 'question') return;
    if (requestId.isEmpty || _items.any((i) => i.requestId == requestId)) {
      return;
    }
    _items.add(PendingInteraction(
        role: role,
        requestId: requestId,
        data: data,
        at: DateTime.now(),
        chatJid: chatJid));
    notifyListeners();
  }

  /// Whether a request from [chatJid] is still waiting on the user.
  bool waitsOn(String chatJid) => _items.any((i) => i.chatJid == chatJid);

  void resolve(String requestId) {
    final before = _items.length;
    _items.removeWhere((i) => i.requestId == requestId);
    if (_items.length != before) notifyListeners();
  }

  /// Drops everything, e.g. when the active session changes and its history
  /// is reloaded (the chat re-adds any request still open).
  void clear() {
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
  }
}
