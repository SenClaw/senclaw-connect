/// Small shared formatting helpers used across feature screens.
library;

import '../services/language_service.dart';

/// Relative "time ago" label from an ISO-8601 string (Vietnamese).
String timeAgoIso(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final dt = DateTime.tryParse(iso);
  if (dt == null) return '';
  return _ago(dt.toLocal());
}

/// Relative "time ago" label from unix seconds (Vietnamese).
String timeAgoEpochSecs(int? secs) {
  if (secs == null || secs == 0) return '';
  return _ago(DateTime.fromMillisecondsSinceEpoch(secs * 1000));
}

/// Relative "time ago" label from unix milliseconds (Vietnamese).
String timeAgoEpochMs(int? ms) {
  if (ms == null || ms == 0) return '';
  return _ago(DateTime.fromMillisecondsSinceEpoch(ms));
}

String _ago(DateTime dt) {
  final diff = DateTime.now().difference(dt);
  if (diff.inSeconds < 60) return tr('vừa xong', 'just now');
  if (diff.inMinutes < 60) {
    return tr('${diff.inMinutes} phút trước', '${diff.inMinutes}m ago');
  }
  if (diff.inHours < 24) {
    return tr('${diff.inHours} giờ trước', '${diff.inHours}h ago');
  }
  if (diff.inDays < 7) {
    return tr('${diff.inDays} ngày trước', '${diff.inDays}d ago');
  }
  final d = dt;
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// Short title from a wiki/file path (basename without extension).
String titleFromPath(String path) {
  final base = path.split('/').last;
  return base.replaceAll(RegExp(r'\.md$'), '').replaceAll('-', ' ');
}

/// "HH:mm" of a local time.
String hourMinute(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Day-relative label for a moment in the near past or future:
/// "hôm nay 12:00", "mai 09:00", "hôm qua 18:00", else "06/12 08:00".
String dayTimeLabel(DateTime local, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = day.difference(today).inDays;
  final hm = hourMinute(local);
  return switch (diff) {
    0 => tr('hôm nay $hm', 'today $hm'),
    1 => tr('mai $hm', 'tomorrow $hm'),
    -1 => tr('hôm qua $hm', 'yesterday $hm'),
    _ =>
      '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')} $hm',
  };
}

/// [dayTimeLabel] of an ISO-8601 string; '' when it does not parse.
String dayTimeLabelIso(String? iso, {DateTime? now}) {
  final dt = iso == null ? null : DateTime.tryParse(iso);
  return dt == null ? '' : dayTimeLabel(dt.toLocal(), now: now);
}

/// 1234 → "1.2K", 1234567 → "1.2M".
String compactCount(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return '$n';
}
