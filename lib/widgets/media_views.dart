import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../media/media_playback.dart';
import '../models/message.dart';
import '../state/chat_controller.dart';
import '../theme.dart';
import '../util/voice_message.dart';

/// Loads the file of [message] into a [MediaPlayback].
MediaPlayback _open(ChatController chat, Message message, MediaInfo info) {
  final p = MediaPlayback(lengthFromName: info.seconds);
  cachedMediaPath(chat, message).then(p.load, onError: (Object e) => p.fail(e));
  return p;
}

SliderThemeData _thin(BuildContext context) => SliderTheme.of(context).copyWith(
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      activeTrackColor: Palette.accent,
      inactiveTrackColor: Palette.border,
      thumbColor: Palette.accent,
    );

/// A recorded voice message: play, jump to any place, speed.
class VoiceBubble extends StatefulWidget {
  const VoiceBubble({super.key, required this.chat, required this.message, required this.info});

  final ChatController chat;
  final Message message;
  final MediaInfo info;

  @override
  State<VoiceBubble> createState() => _VoiceBubbleState();
}

class _VoiceBubbleState extends State<VoiceBubble> {
  late final MediaPlayback _p = _open(widget.chat, widget.message, widget.info);

  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _p,
      builder: (context, _) {
        final failed = _p.error != null;
        final shown = _p.playing || _p.position > Duration.zero ? _p.position : _p.length;
        return Container(
          key: const Key('voice-bubble'),
          width: 260,
          padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
          decoration: BoxDecoration(
            color: Palette.bgTertiary,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Palette.border),
          ),
          child: Row(
            children: [
              IconButton.filled(
                key: const Key('voice-play'),
                tooltip: _p.playing ? 'Pause' : 'Play',
                onPressed: _p.ready ? _p.toggle : null,
                icon: Icon(_p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SliderTheme(
                      data: _thin(context),
                      child: SizedBox(
                        height: 24,
                        child: Slider(
                          key: const Key('voice-seek'),
                          value: _p.progress,
                          onChanged: _p.ready ? _p.seekFraction : null,
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            failed ? 'Could not load' : formatDuration(shown.inSeconds),
                            style: TextStyle(color: Palette.textMuted, fontSize: 12),
                          ),
                        ),
                        InkWell(
                          key: const Key('voice-speed'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: _p.ready ? _p.cycleSpeed : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            child: Text(
                              _p.speed == _p.speed.roundToDouble() ? '${_p.speed.round()}x' : '${_p.speed}x',
                              style: TextStyle(color: Palette.textMuted, fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A video circle: round video, tap to play or pause, a ring and a bar to jump.
class CircleBubble extends StatefulWidget {
  const CircleBubble({super.key, required this.chat, required this.message, required this.info});

  final ChatController chat;
  final Message message;
  final MediaInfo info;

  @override
  State<CircleBubble> createState() => _CircleBubbleState();
}

class _CircleBubbleState extends State<CircleBubble> {
  late final MediaPlayback _p = _open(widget.chat, widget.message, widget.info);
  static const double size = 220;

  @override
  void dispose() {
    _p.dispose();
    super.dispose();
  }

  Widget _video() {
    final c = _p.video;
    if (c == null || !_p.ready) return Container(color: Palette.bgTertiary);
    final s = c.value.size;
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: s.width <= 0 ? 1 : s.width,
        height: s.height <= 0 ? 1 : s.height,
        child: VideoPlayer(c),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _p,
      builder: (context, _) {
        final failed = _p.error != null;
        final shown = _p.playing || _p.position > Duration.zero ? _p.position : _p.length;
        return Column(
          key: const Key('circle-bubble'),
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              key: const Key('circle-tap'),
              onTap: _p.ready ? _p.toggle : null,
              child: SizedBox(
                width: size,
                height: size,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: ClipOval(child: _video()),
                    ),
                    IgnorePointer(
                      child: CircularProgressIndicator(
                        value: _p.progress,
                        strokeWidth: 3,
                        color: Palette.accent,
                        backgroundColor: Colors.transparent,
                      ),
                    ),
                    if (!_p.playing)
                      IgnorePointer(
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: const BoxDecoration(color: Colors.black38, shape: BoxShape.circle),
                            child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: size,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(
                      failed ? 'Could not load' : formatDuration(shown.inSeconds),
                      style: TextStyle(color: Palette.textMuted, fontSize: 12),
                    ),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: _thin(context),
                      child: SizedBox(
                        height: 24,
                        child: Slider(
                          key: const Key('circle-seek'),
                          value: _p.progress,
                          onChanged: _p.ready ? _p.seekFraction : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
