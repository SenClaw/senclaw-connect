import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/relay_providers.dart';
import 'api_client.dart';
import 'language_service.dart';

/// What this device's channel may do, from `GET /api/relay/self`.
///
/// The daemon enforces it on every request (a refused call is a 403 naming
/// the missing scope); this only lets the app hide what would be refused.
/// A daemon from before access levels answers that path with an error, and
/// then nothing is hidden, as before.
class ChannelAccess {
  const ChannelAccess._(this.known, this.preset, this.areas, this.admin, this.approveCards);

  /// Unknown: an older daemon, or not asked yet. Hides nothing.
  static const unknown = ChannelAccess._(false, 'full', {}, {}, true);

  factory ChannelAccess.fromJson(Map<String, dynamic> j) {
    final p = ((j['policy'] as Map?) ?? const {}).cast<String, dynamic>();
    return ChannelAccess._(
      true,
      '${p['preset'] ?? 'custom'}',
      ((p['areas'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', '$v')),
      ((p['admin'] as List?) ?? const []).map((e) => '$e').toSet(),
      p['approveCards'] != false,
    );
  }

  final bool known;
  final String preset;

  /// Area → `read` / `write`; missing is no access.
  final Map<String, String> areas;
  final Set<String> admin;
  final bool approveCards;

  bool canRead(String area) => !known || areas[area] == 'read' || areas[area] == 'write';
  bool canWrite(String area) => !known || areas[area] == 'write';
  bool hasAdmin(String name) => !known || admin.contains(name);

  /// May answer permission cards and approve plans.
  bool get canApprove => !known || (approveCards && canWrite('chat'));
}

/// Fetched again whenever the daemon comes back on the relay, so a level the
/// owner changed on the computer shows after a reconnect or a refresh.
final channelAccessProvider = FutureProvider<ChannelAccess>((ref) async {
  if (!ref.watch(daemonReadyProvider)) return ChannelAccess.unknown;
  try {
    return ChannelAccess.fromJson(await ApiClient().getObject('/api/relay/self'));
  } catch (_) {
    return ChannelAccess.unknown;
  }
});

String _areaName(String area) => switch (area) {
      'chat' => tr('chat', 'chat'),
      'space' => 'Space',
      'code' => tr('phiên code', 'code sessions'),
      'cowork' => 'Cowork',
      'wiki' => tr('wiki và tri thức', 'wiki and knowledge'),
      'auto' => tr('tự động hoá', 'automations'),
      'skills' => tr('skill và pattern', 'skills and patterns'),
      'usage' => tr('mức dùng', 'usage'),
      'plugins' => tr('plugin', 'plugins'),
      'mcp' => 'MCP',
      'hooks' => 'hook',
      'llm' => tr('cấu hình mô hình', 'model settings'),
      'fs' => tr('tệp và trình duyệt trên máy', 'files and browser on the computer'),
      'runtime' => 'runtime',
      'auth' => tr('truy cập và ghép nối', 'access and pairing'),
      'other' => tr('toàn quyền', 'full access'),
      _ => area,
    };

/// A person-facing sentence for a 403 scope such as `write:space`.
String forbiddenMessage(String scope) {
  if (scope == 'chat:other') {
    return tr('Thiết bị này không được xem cuộc trò chuyện đó.',
        'This device may not open that conversation.');
  }
  if (scope == 'approve') {
    return tr('Thiết bị này không được duyệt thẻ xin quyền. Hãy duyệt trên máy tính.',
        'This device may not answer permission cards. Answer it on the computer.');
  }
  final parts = scope.split(':');
  final kind = parts.first;
  final area = _areaName(parts.length > 1 ? parts[1] : scope);
  return switch (kind) {
    'read' => tr('Kênh này chưa được cấp quyền xem $area.',
        'This channel has not been granted access to $area.'),
    'write' => tr('Kênh này chỉ được xem $area, không được thay đổi.',
        'This channel may view $area but not change it.'),
    _ => tr('Kênh này chưa được cấp quyền quản trị: $area. Mở Cài đặt → Kênh trên máy tính để cấp.',
        'This channel has not been granted admin access: $area. Grant it in Settings → Channels on the computer.'),
  };
}
