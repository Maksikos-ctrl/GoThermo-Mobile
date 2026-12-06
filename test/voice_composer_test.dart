import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gothermo_mobile/media/audio_capture.dart';
import 'package:gothermo_mobile/widgets/composer.dart';

/// A microphone that records nothing.
class FakeCapture implements AudioCapture {
  FakeCapture({this.denied = false, this.clip});

  final bool denied;
  final RecordedClip? clip;
  final List<String> calls = [];
  bool _paused = false;

  @override
  Duration get elapsed => const Duration(seconds: 7);

  @override
  bool get paused => _paused;

  @override
  Future<void> start() async {
    calls.add('start');
    if (denied) throw const CaptureDenied();
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _paused = true;
  }

  @override
  Future<void> resume() async {
    calls.add('resume');
    _paused = false;
  }

  @override
  Future<RecordedClip?> stop() async {
    calls.add('stop');
    return clip;
  }

  @override
  Future<void> cancel() async => calls.add('cancel');
}

Future<void> show(
  WidgetTester tester, {
  required FakeCapture capture,
  ValueChanged<RecordedClip>? onVoice,
  VoidCallback? onCircle,
}) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: Composer(
          hint: 'Message',
          onSend: (_) {},
          onAttach: (_) {},
          onVoice: onVoice,
          onCircle: onCircle,
          captureFactory: () => capture,
        ),
      ),
    ),
  ));
}

/// The recording bar has a moving wave, so the screen never "settles".
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

void main() {
  testWidgets('without recording support the send button stays', (tester) async {
    await show(tester, capture: FakeCapture());
    expect(find.byKey(const Key('send')), findsOneWidget);
    expect(find.byKey(const Key('mic')), findsNothing);
    expect(find.byKey(const Key('circle')), findsNothing);
    await close(tester);
  });

  testWidgets('with an empty box the mic and the circle button show', (tester) async {
    await show(tester, capture: FakeCapture(), onVoice: (_) {}, onCircle: () {});
    expect(find.byKey(const Key('mic')), findsOneWidget);
    expect(find.byKey(const Key('circle')), findsOneWidget);
    expect(find.byKey(const Key('send')), findsNothing);
    await close(tester);
  });

  testWidgets('typing brings the send button back', (tester) async {
    await show(tester, capture: FakeCapture(), onVoice: (_) {}, onCircle: () {});
    await tester.enterText(find.byKey(const Key('message-field')), 'hi');
    await tester.pump();
    expect(find.byKey(const Key('send')), findsOneWidget);
    expect(find.byKey(const Key('mic')), findsNothing);
    await close(tester);
  });

  testWidgets('the circle button calls onCircle', (tester) async {
    var called = 0;
    await show(tester, capture: FakeCapture(), onVoice: (_) {}, onCircle: () => called++);
    await tester.tap(find.byKey(const Key('circle')));
    expect(called, 1);
    await close(tester);
  });

  testWidgets('the mic starts a recording; send hands the clip over', (tester) async {
    RecordedClip? got;
    final capture = FakeCapture(clip: const RecordedClip(path: '/tmp/a.m4a', seconds: 7));
    await show(tester, capture: capture, onVoice: (c) => got = c);
    await tester.tap(find.byKey(const Key('mic')));
    await settle(tester);
    expect(find.byKey(const Key('voice-bar')), findsOneWidget);
    expect(find.byKey(const Key('message-field')), findsNothing);
    expect(find.text('0:07'), findsOneWidget);
    expect(capture.calls, ['start']);

    await tester.tap(find.byKey(const Key('rec-send')));
    await settle(tester);
    expect(got?.path, '/tmp/a.m4a');
    expect(got?.seconds, 7);
    expect(find.byKey(const Key('voice-bar')), findsNothing);
    expect(find.byKey(const Key('message-field')), findsOneWidget);
    expect(capture.calls, ['start', 'stop']);
    await close(tester);
  });

  testWidgets('pause and resume', (tester) async {
    final capture = FakeCapture(clip: const RecordedClip(path: '/tmp/a.m4a', seconds: 7));
    await show(tester, capture: capture, onVoice: (_) {});
    await tester.tap(find.byKey(const Key('mic')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('rec-pause')));
    await settle(tester);
    expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    await tester.tap(find.byKey(const Key('rec-pause')));
    await settle(tester);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    expect(capture.calls, ['start', 'pause', 'resume']);
    await close(tester);
  });

  testWidgets('delete throws the recording away and sends nothing', (tester) async {
    var sent = 0;
    final capture = FakeCapture(clip: const RecordedClip(path: '/tmp/a.m4a', seconds: 7));
    await show(tester, capture: capture, onVoice: (_) => sent++);
    await tester.tap(find.byKey(const Key('mic')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('rec-cancel')));
    await settle(tester);
    expect(sent, 0);
    expect(find.byKey(const Key('voice-bar')), findsNothing);
    expect(capture.calls, contains('cancel'));
    expect(capture.calls, isNot(contains('stop')));
    await close(tester);
  });

  testWidgets('a refused microphone closes the bar again', (tester) async {
    var sent = 0;
    await show(tester, capture: FakeCapture(denied: true), onVoice: (_) => sent++);
    await tester.tap(find.byKey(const Key('mic')));
    await settle(tester);
    expect(find.byKey(const Key('voice-bar')), findsNothing);
    expect(find.byKey(const Key('message-field')), findsOneWidget);
    expect(sent, 0);
    await close(tester);
  });
}
