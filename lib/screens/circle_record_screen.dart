import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../media/audio_capture.dart';
import '../theme.dart';
import '../util/voice_message.dart';
import '../widgets/toast.dart';

/// Records a video circle: a round live picture, a ring that fills up to the
/// 60 second limit, and three buttons — send, pause and delete.
/// Pops with the [RecordedClip] when the person sends it, or with null.
class CircleRecordScreen extends StatefulWidget {
  const CircleRecordScreen({super.key});

  @override
  State<CircleRecordScreen> createState() => _CircleRecordScreenState();
}

class _CircleRecordScreenState extends State<CircleRecordScreen> {
  CameraController? _cam;
  final Stopwatch _clock = Stopwatch();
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
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('no camera');
      final front = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final cam = CameraController(front, ResolutionPreset.medium, enableAudio: true);
      _cam = cam;
      await cam.initialize();
      if (!mounted) return;
      await cam.startVideoRecording();
      if (!mounted) return;
      _clock
        ..reset()
        ..start();
      setState(() => _ready = true);
      _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (!mounted) return;
        setState(() {});
        if (_clock.elapsed.inSeconds >= maxCircleSeconds) _send();
      });
    } on Object catch (e) {
      if (!mounted) return;
      showToast(context, recordErrorText(e, RecordKind.circle));
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    final cam = _cam;
    if (cam != null) unawaited(_release(cam, deleteFile: !_finishing));
    super.dispose();
  }

  /// Stops the camera for good; throws the recording away unless it was sent.
  Future<void> _release(CameraController cam, {required bool deleteFile}) async {
    try {
      if (cam.value.isRecordingVideo) {
        final file = await cam.stopVideoRecording();
        if (deleteFile) await File(file.path).delete();
      }
    } on Object {
      // Nothing recorded yet.
    }
    await cam.dispose();
  }

  Future<void> _togglePause() async {
    final cam = _cam;
    if (cam == null || !_ready || _finishing) return;
    if (_paused) {
      await cam.resumeVideoRecording();
      _clock.start();
    } else {
      await cam.pauseVideoRecording();
      _clock.stop();
    }
    if (mounted) setState(() => _paused = !_paused);
  }

  Future<void> _send() async {
    final cam = _cam;
    if (cam == null || !_ready || _finishing) return;
    _finishing = true;
    _tick?.cancel();
    _clock.stop();
    final seconds = _clock.elapsed.inMilliseconds / 1000;
    try {
      final file = await cam.stopVideoRecording();
      if (!mounted) return;
      Navigator.of(context).pop(RecordedClip(path: file.path, seconds: seconds < 1 ? 1 : seconds.round()));
    } on Object catch (e) {
      if (!mounted) return;
      showToast(context, recordErrorText(e, RecordKind.circle));
      Navigator.of(context).pop();
    }
  }

  void _cancel() {
    if (_finishing) return;
    Navigator.of(context).pop();
  }

  Widget _preview(double size) {
    final cam = _cam;
    if (cam == null || !_ready) {
      return const Center(child: CircularProgressIndicator(color: Colors.white54));
    }
    // The preview is landscape; turn it upright and fill the circle.
    final s = cam.value.previewSize ?? const Size(4, 3);
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: s.height, height: s.width, child: CameraPreview(cam)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final side = (width * 0.78).clamp(180.0, 320.0);
    final elapsed = _clock.elapsed;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                key: const Key('circle-preview'),
                width: side,
                height: side,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(7),
                      child: ClipOval(child: Container(color: Colors.black, child: _preview(side))),
                    ),
                    CircularProgressIndicator(
                      value: (elapsed.inMilliseconds / (maxCircleSeconds * 1000)).clamp(0.0, 1.0),
                      strokeWidth: 3,
                      color: _paused ? Colors.white54 : Colors.white,
                      backgroundColor: Colors.white12,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(20)),
                child: Text(
                  '${formatDuration(elapsed.inSeconds)} / ${formatDuration(maxCircleSeconds)}',
                  key: const Key('circle-time'),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton.filledTonal(
                    key: const Key('circle-cancel'),
                    tooltip: 'Delete',
                    iconSize: 28,
                    onPressed: _cancel,
                    icon: const Icon(Icons.delete_outline),
                  ),
                  const SizedBox(width: 26),
                  IconButton.filledTonal(
                    key: const Key('circle-pause'),
                    tooltip: _paused ? 'Resume' : 'Pause',
                    iconSize: 28,
                    onPressed: _ready ? _togglePause : null,
                    icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
                  ),
                  const SizedBox(width: 26),
                  IconButton.filled(
                    key: const Key('circle-send'),
                    tooltip: 'Send',
                    iconSize: 28,
                    style: IconButton.styleFrom(backgroundColor: Palette.accent),
                    onPressed: _ready ? _send : null,
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
