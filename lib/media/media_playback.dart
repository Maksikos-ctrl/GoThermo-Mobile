import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../models/message.dart';
import '../state/chat_controller.dart';
import '../util/voice_message.dart';

/// Writes a chat file to a temporary file once (the players need a path).
Future<String> cachedMediaPath(ChatController chat, Message message) async {
  final dir = await getTemporaryDirectory();
  final folder = Directory('${dir.path}/media');
  if (!await folder.exists()) await folder.create(recursive: true);
  final safeId = message.fileId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  final file = File('${folder.path}/$safeId.${extensionOf(message.fileName, fallback: 'bin')}');
  if (!await file.exists() || await file.length() == 0) {
    await file.writeAsBytes(await chat.fileBytes(message.fileId), flush: true);
  }
  return file.path;
}

/// Only one voice message or circle plays at a time: starting one stops the other.
class PlaybackFocus {
  static VideoPlayerController? _current;

  static void claim(VideoPlayerController c) {
    final previous = _current;
    if (previous != null && previous != c) previous.pause();
    _current = c;
  }

  static void release(VideoPlayerController c) {
    if (_current == c) _current = null;
  }
}

/// Plays one voice message or circle: play / pause, jump anywhere, speed.
/// Voice messages are audio only; the same player handles both.
class MediaPlayback extends ChangeNotifier {
  MediaPlayback({required this.lengthFromName});

  /// The length written in the file name, used until the player knows its own.
  final int? lengthFromName;

  VideoPlayerController? _c;
  bool _disposed = false;
  Duration _position = Duration.zero;
  Duration _reported = Duration.zero;
  bool _playing = false;
  double _speed = 1;
  String? _error;

  VideoPlayerController? get video => _c;
  bool get ready => _c != null && _c!.value.isInitialized;
  bool get playing => _playing;
  double get speed => _speed;
  String? get error => _error;
  Duration get position => _position;
  Duration get length => playbackLength(_reported, lengthFromName);

  /// 0..1
  double get progress {
    final total = length.inMilliseconds;
    if (total <= 0) return 0;
    return (_position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  Future<void> load(String path) async {
    try {
      final c = VideoPlayerController.file(File(path));
      _c = c;
      await c.initialize();
      if (_disposed) {
        await c.dispose();
        return;
      }
      _reported = c.value.duration;
      c.addListener(_onTick);
    } on Object catch (e) {
      _error = '$e';
    }
    _notify();
  }

  void fail(Object e) {
    _error = '$e';
    _notify();
  }

  void _onTick() {
    final c = _c;
    if (c == null || _disposed) return;
    final v = c.value;
    _reported = v.duration;
    if (v.isCompleted) {
      // Played to the end: wait at the start for the next play.
      PlaybackFocus.release(c);
      _position = Duration.zero;
      _playing = false;
      c.pause();
      c.seekTo(Duration.zero);
    } else {
      _position = v.position;
      _playing = v.isPlaying;
    }
    _notify();
  }

  Future<void> toggle() async {
    final c = _c;
    if (c == null || !ready) return;
    if (_playing) {
      await c.pause();
    } else {
      PlaybackFocus.claim(c);
      await c.setPlaybackSpeed(_speed);
      await c.play();
    }
  }

  /// Jumps to a place in the recording, 0..1.
  Future<void> seekFraction(double fraction) async {
    final c = _c;
    if (c == null || !ready) return;
    final ms = (length.inMilliseconds * fraction.clamp(0.0, 1.0)).round();
    _position = Duration(milliseconds: ms);
    _notify();
    await c.seekTo(_position);
  }

  /// Moves by some seconds, back or forward.
  Future<void> nudge(int seconds) async {
    final total = length.inMilliseconds;
    if (total <= 0) return;
    final ms = (_position.inMilliseconds + seconds * 1000).clamp(0, total);
    await seekFraction(ms / total);
  }

  static const speeds = <double>[1, 1.5, 2];

  Future<void> cycleSpeed() async {
    _speed = speeds[(speeds.indexOf(_speed) + 1) % speeds.length];
    _notify();
    final c = _c;
    if (c != null && ready) await c.setPlaybackSpeed(_speed);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    final c = _c;
    if (c != null) {
      PlaybackFocus.release(c);
      c.removeListener(_onTick);
      c.dispose();
    }
    super.dispose();
  }
}
