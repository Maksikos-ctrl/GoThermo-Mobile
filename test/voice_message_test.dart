import 'package:flutter_test/flutter_test.dart';
import 'package:gothermo_mobile/util/voice_message.dart';

void main() {
  group('mediaInfo', () {
    test('recognises a voice message and its length', () {
      expect(mediaInfo('voice-1733400000-12s.m4a', 'audio/mp4'), const MediaInfo(RecordKind.voice, 12));
      expect(mediaInfo('voice-1733400000-75s.webm', 'audio/webm')?.seconds, 75);
    });

    test('recognises a circle', () {
      expect(mediaInfo('circle-1733400000-34s.mp4', 'video/mp4'), const MediaInfo(RecordKind.circle, 34));
    });

    test('accepts a name without the length', () {
      expect(mediaInfo('voice-1733400000.m4a', 'audio/mp4'), const MediaInfo(RecordKind.voice, null));
    });

    test('leaves other files alone', () {
      expect(mediaInfo('song.mp3', 'audio/mpeg'), isNull);
      expect(mediaInfo('voice-notes.txt', 'text/plain'), isNull);
      expect(mediaInfo('', ''), isNull);
    });

    test('needs a matching media type, so a renamed file is not played', () {
      expect(mediaInfo('voice-1733400000-5s.webm', 'application/octet-stream'), isNull);
      expect(mediaInfo('circle-1733400000-5s.webm', 'audio/webm'), isNull);
    });
  });

  group('recordingFileName', () {
    test('builds a name that mediaInfo reads back', () {
      final name = recordingFileName(RecordKind.voice, 'M4A', 11.6, now: DateTime.fromMillisecondsSinceEpoch(1733400000999));
      expect(name, 'voice-1733400000-12s.m4a');
      expect(mediaInfo(name, 'audio/mp4')?.seconds, 12);
    });

    test('never writes 0s and has a default ending', () {
      expect(recordingFileName(RecordKind.circle, '', 0.1, now: DateTime.fromMillisecondsSinceEpoch(5000)), 'circle-5-1s.mp4');
      expect(recordingFileName(RecordKind.voice, '', 3, now: DateTime.fromMillisecondsSinceEpoch(5000)), 'voice-5-3s.m4a');
    });

    test('keeps only letters and digits of the ending', () {
      expect(recordingFileName(RecordKind.voice, '../x', 2, now: DateTime.fromMillisecondsSinceEpoch(0)), 'voice-0-2s.x');
    });
  });

  group('recordingMime', () {
    test('voice', () {
      expect(recordingMime(RecordKind.voice, '/tmp/a.m4a'), 'audio/mp4');
      expect(recordingMime(RecordKind.voice, 'a.webm'), 'audio/webm');
      expect(recordingMime(RecordKind.voice, 'a.aac'), 'audio/aac');
      expect(recordingMime(RecordKind.voice, 'noending'), 'audio/mp4');
    });

    test('circle', () {
      expect(recordingMime(RecordKind.circle, '/tmp/a.mp4'), 'video/mp4');
      expect(recordingMime(RecordKind.circle, 'a.MOV'), 'video/quicktime');
      expect(recordingMime(RecordKind.circle, 'a.webm'), 'video/webm');
    });
  });

  test('extensionOf falls back when the path has none', () {
    expect(extensionOf('/data/x/rec.m4a', fallback: 'aac'), 'm4a');
    expect(extensionOf('/data/x/rec', fallback: 'aac'), 'aac');
    expect(extensionOf('/data/x/rec.', fallback: 'mp4'), 'mp4');
  });

  test('formatDuration', () {
    expect(formatDuration(7), '0:07');
    expect(formatDuration(75.9), '1:15');
    expect(formatDuration(-3), '0:00');
    expect(formatDuration(double.nan), '0:00');
  });

  test('playbackLength prefers what the player reports', () {
    expect(playbackLength(const Duration(seconds: 9), 12), const Duration(seconds: 9));
    expect(playbackLength(Duration.zero, 12), const Duration(seconds: 12));
    expect(playbackLength(Duration.zero, null), Duration.zero);
  });

  test('limits', () {
    expect(maxSecondsFor(RecordKind.voice), 300);
    expect(maxSecondsFor(RecordKind.circle), 60);
  });

  test('recordErrorText explains the common failures', () {
    expect(recordErrorText('CameraException(CameraAccessDenied)', RecordKind.circle), contains('camera'));
    expect(recordErrorText('permission denied', RecordKind.voice), contains('microphone'));
    expect(recordErrorText('boom', RecordKind.voice), 'Could not start the microphone');
  });
}
