import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config_service.dart';
import 'connect_qr.dart';
import 'language_service.dart';

/// Verifies a `senclaw://connect` (or legacy `semaclaw://connect`) link with
/// its hub and saves the pairing. Shared by the QR scanner and "paste link".
///
/// Returns null once paired, otherwise the message to show the user.
Future<String?> verifyAndSavePairing(String code) async {
  final link = code.trim();
  if (!isConnectQr(link)) {
    return tr('Đây không phải liên kết kết nối SenClaw',
        'This is not a SenClaw connect link');
  }
  final q = Uri.parse(link).queryParameters;
  final cid = q['cid'];
  final key = q['key'];
  final token = q['token'];
  final config = ConfigService();
  // A hub set by hand on the welcome screen wins over the one in the link.
  final savedHub = (await config.hubUrl)?.trim();
  final hub =
      (savedHub != null && savedHub.isNotEmpty) ? savedHub : q['hub'];
  if (hub == null || cid == null || key == null || token == null) {
    return tr('Liên kết thiếu thông tin kết nối',
        'The link is missing connection details');
  }
  try {
    base64.decode(key);
  } on FormatException {
    return tr('Khoá mã hoá trong liên kết không hợp lệ',
        'The encryption key in the link is not valid');
  }
  final base = hub.endsWith('/') ? hub.substring(0, hub.length - 1) : hub;
  try {
    final response = await http.post(
      Uri.parse('$base/v1/channels/verify'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'channel_id': cid, 'access_token': token}),
    );
    if (response.statusCode != 200) {
      return tr('Hub không xác minh được kênh (${response.statusCode})',
          'The hub could not verify the channel (${response.statusCode})');
    }
    final data = jsonDecode(response.body);
    if (data is! Map || data['valid'] != true) {
      return tr('Xác minh thất bại: token không hợp lệ',
          'Verification failed: invalid token');
    }
  } catch (e) {
    return tr('Lỗi kết nối: $e', 'Connection error: $e');
  }
  await config.savePairingData(
    hubUrl: hub,
    relayUrl: hub,
    channelId: cid,
    encryptionKey: key,
    accessToken: token,
  );
  return null;
}
