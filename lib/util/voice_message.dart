/// Voice messages and video circles are ordinary file messages. The kind and the
/// length live in the file name, the same way the web app writes them, so the
/// server and every client agree without any change:
///   voice-1733400000-12s.m4a    a voice message, 12 seconds
///   circle-1733400000-34s.mp4   a video circle, 34 seconds
/// Anything else (a song, a clip from the gallery) stays a normal attachment.
library;

enum RecordKind { voice, circle }

const maxVoiceSeconds = 5 * 60;
const maxCircleSeconds = 60;

int maxSecondsFor(RecordKind kind) => kind == RecordKind.voice ? maxVoiceSeconds : maxCircleSeconds;

class MediaInfo {
  const MediaInfo(this.kind, this.seconds);
  final RecordKind kind;

  /// The length written in the name, or null when the name has none.
  final int? seconds;

  @override
  bool operator ==(Object other) => other is MediaInfo && other.kind == kind && other.seconds == seconds;

  @override
  int get hashCode => Object.hash(kind, seconds);
}

final _nameRe = RegExp(r'^(voice|circle)-\d+(?:-(\d+)s)?\.[a-z0-9]+$', caseSensitive: false);

/// Tells whether a file message is a recorded voice message or circle.
MediaInfo? mediaInfo(String fileName, String mimeType) {
  final m = _nameRe.firstMatch(fileName);
  if (m == null) return null;
  final kind = m.group(1)!.toLowerCase() == 'voice' ? RecordKind.voice : RecordKind.circle;
  final mime = mimeType.toLowerCase();
  if (kind == RecordKind.voice && !mime.startsWith('audio/')) return null;
  if (kind == RecordKind.circle && !mime.startsWith('video/')) return null;
  final s = m.group(2);
  return MediaInfo(kind, s == null ? null : int.parse(s));
}

String _extension(String name) {
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return '';
  return name.substring(dot + 1).toLowerCase();
}

/// "voice-1733400000-12s.m4a". [seconds] is rounded and never 0.
String recordingFileName(RecordKind kind, String extension, num seconds, {DateTime? now}) {
  final secs = seconds.round() < 1 ? 1 : seconds.round();
  final stamp = ((now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000);
  final ext = extension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  return '${kind.name}-$stamp-${secs}s.${ext.isEmpty ? (kind == RecordKind.voice ? 'm4a' : 'mp4') : ext}';
}

/// The media type to tell the server for a recording, from its file name.
String recordingMime(RecordKind kind, String fileNameOrPath) {
  final ext = _extension(fileNameOrPath);
  if (kind == RecordKind.voice) {
    return switch (ext) {
      'webm' => 'audio/webm',
      'ogg' || 'opus' => 'audio/ogg',
      'aac' => 'audio/aac',
      'mp3' => 'audio/mpeg',
      'wav' => 'audio/wav',
      _ => 'audio/mp4', // m4a, mp4
    };
  }
  return switch (ext) {
    'webm' => 'video/webm',
    'mov' => 'video/quicktime',
    _ => 'video/mp4',
  };
}

/// The file ending a recording on this phone has, from its path.
String extensionOf(String path, {required String fallback}) {
  final e = _extension(path);
  return e.isEmpty ? fallback : e;
}

/// 75 -> "1:15", 7 -> "0:07"
String formatDuration(num totalSeconds) {
  final s = totalSeconds.isNaN || totalSeconds < 0 ? 0 : totalSeconds.floor();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// The length to show for a player: the player's own once it knows it,
/// otherwise the one written in the file name.
Duration playbackLength(Duration playerReports, int? secondsFromName) {
  if (playerReports > Duration.zero) return playerReports;
  return Duration(seconds: secondsFromName ?? 0);
}

/// What to tell the person when the microphone or camera cannot be used.
String recordErrorText(Object error, RecordKind kind) {
  final what = kind == RecordKind.voice ? 'microphone' : 'camera';
  final text = '$error'.toLowerCase();
  if (text.contains('denied') || text.contains('permission') || text.contains('notallowed')) {
    return 'Allow access to the $what in Settings to record';
  }
  if (text.contains('no camera') || text.contains('nocamera') || text.contains('not found')) {
    return 'No $what found';
  }
  return 'Could not start the $what';
}
