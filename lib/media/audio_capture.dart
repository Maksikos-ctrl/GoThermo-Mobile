import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';


/// A finished recording, still in a temporary file.
class RecordedClip {
  const RecordedClip({required this.path, required this.seconds});
  final String path;
  final int seconds;
}

/// The microphone is not allowed.
class CaptureDenied implements Exception {
  const CaptureDenied();
  @override
  String toString() => 'permission denied';
}

/// Records a voice message. A small interface so tests can use a fake.
abstract class AudioCapture {
  /// Time recorded so far, not counting pauses.
  Duration get elapsed;
  bool get paused;

  /// Throws [CaptureDenied] when the microphone is not allowed.
  Future<void> start();
  Future<void> pause();
  Future<void> resume();

  /// Stops and returns the file, or null when nothing was recorded.
  Future<RecordedClip?> stop();

  /// Stops and throws the recording away.
  Future<void> cancel();
}

/// The phone's microphone, through the `record` package (AAC in an .m4a file).
class DeviceAudioCapture implements AudioCapture {
  final AudioRecorder _rec = AudioRecorder();
  final Stopwatch _clock = Stopwatch();
  bool _paused = false;

  @override
  Duration get elapsed => _clock.elapsed;

  @override
  bool get paused => _paused;

  @override
  Future<void> start() async {
    if (!await _rec.hasPermission()) throw const CaptureDenied();
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/rec-${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _rec.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100, numChannels: 1),
      path: path,
    );
    _clock
      ..reset()
      ..start();
  }

  @override
  Future<void> pause() async {
    if (_paused) return;
    await _rec.pause();
    _clock.stop();
    _paused = true;
  }

  @override
  Future<void> resume() async {
    if (!_paused) return;
    await _rec.resume();
    _clock.start();
    _paused = false;
  }

  @override
  Future<RecordedClip?> stop() async {
    _clock.stop();
    final seconds = _clock.elapsed.inMilliseconds / 1000;
    final path = await _rec.stop();
    await _rec.dispose();
    if (path == null) return null;
    final file = File(path);
    if (!await file.exists() || await file.length() == 0) return null;
    return RecordedClip(path: path, seconds: seconds < 1 ? 1 : seconds.round());
  }

  @override
  Future<void> cancel() async {
    _clock.stop();
    try {
      await _rec.cancel();
      await _rec.dispose();
    } on Object {
      // Already stopped: nothing to throw away.
    }
  }
}
