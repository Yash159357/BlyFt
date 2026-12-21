import 'dart:async';

/// One Server-Sent Event: `event:` name (default "message") and its `data:`.
class SseEvent {
  const SseEvent(this.event, this.data);
  final String event;
  final String data;

  @override
  String toString() => 'SseEvent($event, $data)';
}

/// Turns SSE text lines into events. Handles multi-line `data:`, comments
/// (`:`), and a final event without a trailing blank line. Works the same
/// whether the body arrives in tiny chunks or all at once (a proxy that
/// buffers the stream).
///
/// A plain transformer, not an `async*` generator, so cancelling the
/// subscription cancels the underlying (network) stream immediately.
Stream<SseEvent> parseSse(Stream<String> lines) {
  var event = 'message';
  final data = <String>[];
  return lines.transform(
    StreamTransformer<String, SseEvent>.fromHandlers(
      handleData: (raw, sink) {
        final line = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
        if (line.isEmpty) {
          if (data.isNotEmpty) sink.add(SseEvent(event, data.join('\n')));
          event = 'message';
          data.clear();
          return;
        }
        if (line.startsWith(':')) return;
        final colon = line.indexOf(':');
        final field = colon < 0 ? line : line.substring(0, colon);
        var value = colon < 0 ? '' : line.substring(colon + 1);
        if (value.startsWith(' ')) value = value.substring(1);
        if (field == 'event') {
          event = value;
        } else if (field == 'data') {
          data.add(value);
        }
      },
      handleDone: (sink) {
        if (data.isNotEmpty) sink.add(SseEvent(event, data.join('\n')));
        sink.close();
      },
    ),
  );
}
