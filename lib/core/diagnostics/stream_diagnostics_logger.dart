import 'package:flutter/foundation.dart';
import 'package:volleylive/core/security/log_sanitizer.dart';

/// Lightweight structured diagnostic logger for camera, encoder, transport,
/// and director preview pipelines.
///
/// Format:
/// `[VL-DIAG] ts=<ISO-8601> elapsedMs=<ms> comp=<component> event=<event> k=v ...`
class StreamDiagnosticsLogger {
  static DateTime? _broadcastStartAt;

  /// Marks the start of a broadcast / live preview session so all subsequent
  /// logs report `elapsedMs` relative to broadcast start.
  static void markBroadcastStart({
    required String source,
    bool forceReset = false,
  }) {
    if (_broadcastStartAt == null || forceReset) {
      _broadcastStartAt = DateTime.now();
      log(
        'DiagClock',
        'broadcast_clock_started',
        fields: {'source': source, 'forceReset': forceReset},
      );
    }
  }

  /// Marks the end of a broadcast session.
  static void markBroadcastStop({required String source}) {
    final elapsed = elapsedMs;
    log(
      'DiagClock',
      'broadcast_clock_stopped',
      fields: {'source': source, 'totalElapsedMs': elapsed},
    );
    _broadcastStartAt = null;
  }

  /// Milliseconds elapsed since broadcast start, or `-1` if no session active.
  static int get elapsedMs {
    final started = _broadcastStartAt;
    if (started == null) return -1;
    return DateTime.now().difference(started).inMilliseconds;
  }

  /// Emits a single structured diagnostic line with exact timestamp and
  /// `elapsedMs`. Sensitive values are sanitized when [sanitize] is true.
  static void log(
    String component,
    String event, {
    Map<String, Object?> fields = const {},
    bool sanitize = false,
  }) {
    final now = DateTime.now();
    final ts = now.toIso8601String();
    final elapsed = _broadcastStartAt == null
        ? -1
        : now.difference(_broadcastStartAt!).inMilliseconds;

    final buffer = StringBuffer()
      ..write('[VL-DIAG] ts=')
      ..write(ts)
      ..write(' elapsedMs=')
      ..write(elapsed)
      ..write(' comp=')
      ..write(component)
      ..write(' event=')
      ..write(event);

    for (final entry in fields.entries) {
      if (entry.value == null) continue;
      final rawVal = entry.value.toString().replaceAll('\n', ' ').trim();
      final safeVal = sanitize ? LogSanitizer.sanitize(rawVal) : rawVal;
      buffer
        ..write(' ')
        ..write(entry.key)
        ..write('=')
        ..write(safeVal);
    }

    debugPrint(buffer.toString());
  }
}
