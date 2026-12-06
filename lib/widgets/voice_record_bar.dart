import 'dart:async';

import 'package:flutter/material.dart';

import '../media/audio_capture.dart';
import '../theme.dart';
import '../util/voice_message.dart';

/// Takes the place of the message box while a voice message is recorded:
/// delete, timer with a moving wave, pause / resume, send.
class VoiceRecordBar extends StatefulWidget {
  const VoiceRecordBar({
    super.key,
    required this.capture,
    required this.onCancel,
    required this.onDone,
    required this.onError,
  });

  final AudioCapture capture;
  final VoidCallback onCancel;
  final ValueChanged<RecordedClip> onDone;
  final ValueChanged<String> onError;

  @override
  State<VoiceRecordBar> createState() => _VoiceRecordBarState();
}

class _VoiceRecordBarState extends State<VoiceRecordBar> with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  Timer? _tick;
  bool _ready = false;
  bool _paused = false;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  Future<void> _begin() async {
    try {
      await widget.capture.start();
    } on Object catch (e) {
      if (!mounted) return;
      widget.onError(recordErrorText(e, RecordKind.voice));
      widget.onCancel();
      return;
    }
    if (!mounted) {
      unawaited(widget.capture.cancel());
      return;
    }
    setState(() => _ready = true);
    _wave.repeat(reverse: true);
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      setState(() {});
      if (widget.capture.elapsed.inSeconds >= maxVoiceSeconds) _send();
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _wave.dispose();
    // Leaving without sending throws the recording away.
    if (!_finishing) unawaited(widget.capture.cancel());
    super.dispose();
  }

  Future<void> _togglePause() async {
    if (!_ready || _finishing) return;
    if (_paused) {
      await widget.capture.resume();
      _wave.repeat(reverse: true);
    } else {
      await widget.capture.pause();
      _wave.stop();
    }
    if (mounted) setState(() => _paused = !_paused);
  }

  Future<void> _send() async {
    if (!_ready || _finishing) return;
    _finishing = true;
    _tick?.cancel();
    final clip = await widget.capture.stop();
    if (!mounted) return;
    if (clip == null) {
      widget.onError('Nothing was recorded');
      widget.onCancel();
      return;
    }
    widget.onDone(clip);
  }

  void _cancel() {
    if (_finishing) return;
    widget.onCancel();
  }

  @override
  Widget build(BuildContext context) {
    final time = formatDuration(widget.capture.elapsed.inSeconds);
    return Container(
      key: const Key('voice-bar'),
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: Palette.bgTertiary,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Palette.border),
      ),
      child: Row(
        children: [
          IconButton(
            key: const Key('rec-cancel'),
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_outline),
            onPressed: _cancel,
          ),
          Text(time, key: const Key('rec-time'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          const SizedBox(width: 12),
          Expanded(child: _Wave(animation: _wave, color: Palette.accent)),
          IconButton(
            key: const Key('rec-pause'),
            tooltip: _paused ? 'Resume' : 'Pause',
            icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
            onPressed: _ready ? _togglePause : null,
          ),
          IconButton.filled(
            key: const Key('rec-send'),
            tooltip: 'Send',
            icon: const Icon(Icons.arrow_upward_rounded),
            onPressed: _ready ? _send : null,
          ),
        ],
      ),
    );
  }
}

class _Wave extends StatelessWidget {
  const _Wave({required this.animation, required this.color});

  final Animation<double> animation;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 28,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (var i = 0; i < 22; i++)
              Container(
                width: 3,
                height: 5 + 21 * _level(i, animation.value),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
              ),
          ],
        ),
      ),
    );
  }

  double _level(int i, double t) {
    final phase = (i % 7) / 7;
    final v = (t + phase) % 1.0;
    return v < 0.5 ? v * 2 : (1 - v) * 2;
  }
}
