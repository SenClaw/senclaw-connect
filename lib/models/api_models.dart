import 'dart:convert';
import 'dart:typed_data';

/// Result of a REST call tunnelled over the relay (API_RESP frame).
class ApiResponse {
  final String requestId;
  final int status;
  final String body;

  /// The response's Content-Type (when the daemon reported one).
  final String? contentType;

  /// When true, [body] is base64-encoded binary (images/fonts/wasm) rather than
  /// UTF-8 text — used by the Space-app webview proxy.
  final bool bodyBase64;

  const ApiResponse({
    required this.requestId,
    required this.status,
    required this.body,
    this.contentType,
    this.bodyBase64 = false,
  });

  bool get isOk => status >= 200 && status < 300;

  /// Raw response bytes, decoding base64 when needed.
  Uint8List get bytes => bodyBase64
      ? base64Decode(body)
      : Uint8List.fromList(utf8.encode(body));

  factory ApiResponse.fromJson(Map<String, dynamic> json) => ApiResponse(
    requestId: (json['requestId'] ?? '').toString(),
    status: (json['status'] as num?)?.toInt() ?? 0,
    body: (json['body'] ?? '').toString(),
    contentType: json['contentType'] as String?,
    bodyBase64: json['bodyBase64'] == true,
  );
}

/// A server-pushed event delivered over the relay (API_EVENT frame).
class ApiEvent {
  final String topic;
  final dynamic data;

  const ApiEvent({required this.topic, this.data});

  factory ApiEvent.fromJson(Map<String, dynamic> json) =>
      ApiEvent(topic: (json['topic'] ?? '').toString(), data: json['data']);
}

/// A file the agent sent over the relay (control frame FILE_SEND / 20).
/// [dataUrl] is a `data:<mime>;base64,…` payload — the daemon caps it at
/// 8 MiB before encoding, so it is safe to hold in memory.
class InboundFile {
  final String jid;
  final String name;
  final String mime;
  final int size;
  final String? caption;
  final String dataUrl;

  const InboundFile({
    required this.jid,
    required this.name,
    required this.mime,
    required this.size,
    required this.dataUrl,
    this.caption,
  });

  bool get isImage => mime.startsWith('image/');

  factory InboundFile.fromJson(Map<String, dynamic> json) => InboundFile(
        jid: (json['jid'] ?? '').toString(),
        name: (json['name'] ?? 'file').toString(),
        mime: (json['mime'] ?? 'application/octet-stream').toString(),
        size: (json['size'] as num?)?.toInt() ?? 0,
        caption: json['caption']?.toString(),
        dataUrl: (json['dataUrl'] ?? '').toString(),
      );
}

/// Thrown when a tunnelled REST call fails (non-2xx, timeout, no transport).
class ApiException implements Exception {
  final int status;
  final String message;

  /// What the daemon said this device lacks (`write:space`, `admin:mcp`),
  /// on a 403 from the channel's access level.
  final String? scope;

  const ApiException(this.status, this.message, {this.scope});

  /// Refused by this device's access level rather than failed.
  bool get forbidden => status == 403 && scope != null;

  @override
  String toString() => 'ApiException($status): $message';
}
