import 'package:flutter_test/flutter_test.dart';
import 'package:park_app/media/video/player_controller.dart';
import 'package:park_app/ui/pages/player_page.dart';
import 'package:park_protocol/park_protocol.dart' show Subtitle, VideoStream;

import 'media_harness.dart';

VideoSource buildSource() => VideoSource.fromChapter(
      title: '第 1 集 礁石',
      streams: const <VideoStream>[
        VideoStream(url: 'source-360', type: 'mp4', quality: '360p'),
        VideoStream(url: 'source-1080', type: 'hls', quality: '1080p'),
      ],
      subtitles: const <Subtitle>[
        Subtitle(url: 'sub-zh', lang: '中文'),
      ],
    );

void main() {
  group('PlayerController 抽象（fake）', () {
    test('play / pause / seek / setQuality / setSubtitle / 倍速', () async {
      final FakePlayerController controller = FakePlayerController(
        initialDuration: const Duration(minutes: 10),
      );
      await controller.load(buildSource());
      await controller.play();
      await controller.seek(const Duration(seconds: 42));
      await controller.setQuality('1080p');
      await controller.setSubtitle(
        const SubtitleOption(label: '中文', url: 'sub-zh', lang: '中文'),
      );
      await controller.setSpeed(1.5);

      final PlayerSnapshot snapshot = controller.snapshot.value;
      expect(snapshot.playing, isTrue);
      expect(snapshot.position, const Duration(seconds: 42));
      expect(snapshot.quality, '1080p');
      expect(snapshot.subtitle?.label, '中文');
      expect(snapshot.speed, 1.5);
      expect(controller.calls, contains('quality:1080p'));
      expect(controller.calls, contains('subtitle:中文'));
    });

    test('播完标记 completed，并夹住越界 seek', () async {
      final FakePlayerController controller = FakePlayerController(
        initialDuration: const Duration(minutes: 1),
      );
      await controller.load(buildSource());
      await controller.play();
      await controller.seek(const Duration(hours: 5));
      expect(controller.snapshot.value.position, const Duration(minutes: 1));
      expect(controller.snapshot.value.completed, isTrue);
      await controller.seek(const Duration(seconds: -30));
      expect(controller.snapshot.value.position, Duration.zero);
    });

    test('VideoSource 画质列表与默认画质', () {
      final VideoSource source = buildSource();
      expect(source.streams.map((VideoStreamOption s) => s.label).toList(),
          <String>['360p', '1080p']);
      expect(source.defaultQuality, '360p');
      expect(source.streamFor('1080p')?.format, 'hls');
      expect(source.subtitles.single.label, '中文');
    });
  });

  group('播放页', () {
    testWidgets('断点续播：按 resumeAt 载入并自动播放', (WidgetTester tester) async {
      final FakePlayerController controller = FakePlayerController(
        initialDuration: const Duration(minutes: 10),
      );

      await pumpMediaPage(
        tester,
        PlayerPage(
          controller: controller,
          source: buildSource(),
          chapterId: 'ep-1',
          resumeAt: const Duration(seconds: 30),
        ),
      );

      expect(controller.loadedStartAt, const Duration(seconds: 30));
      expect(controller.calls, contains('play'));
      expect(find.text('00:30'), findsOneWidget);
      expect(find.text('第 1 集 礁石'), findsOneWidget);
    });

    testWidgets('播放进度按秒落库', (WidgetTester tester) async {
      final FakePlayerController controller = FakePlayerController(
        initialDuration: const Duration(minutes: 10),
      );
      final RecordingProgressSink sink = RecordingProgressSink();

      await pumpMediaPage(
        tester,
        PlayerPage(
          controller: controller,
          source: buildSource(),
          chapterId: 'ep-1',
          resumeAt: const Duration(seconds: 30),
          progressSink: sink,
        ),
      );

      controller.advance(const Duration(seconds: 3));
      await tester.pump();

      expect(sink.saved['ep-1'], 33);
    });

    testWidgets('双击暂停 / 单击按钮继续', (WidgetTester tester) async {
      final FakePlayerController controller = FakePlayerController();

      await pumpMediaPage(
        tester,
        PlayerPage(
          controller: controller,
          source: buildSource(),
          chapterId: 'ep-1',
        ),
      );

      // 视频区（避开 HUD 按钮）双击暂停。
      final Offset videoArea = tester.getTopLeft(find.byType(PlayerPage)) +
          const Offset(400, 300);
      await tester.tapAt(videoArea);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(videoArea);
      await tester.pumpAndSettle();
      expect(controller.calls, contains('pause'));

      await tester.tap(find.byTooltip('播放'));
      await tester.pumpAndSettle();
      expect(controller.snapshot.value.playing, isTrue);
    });

    testWidgets('左右滑动 10 s 快进快退', (WidgetTester tester) async {
      final FakePlayerController controller = FakePlayerController(
        initialDuration: const Duration(minutes: 10),
      );

      await pumpMediaPage(
        tester,
        PlayerPage(
          controller: controller,
          source: buildSource(),
          chapterId: 'ep-1',
          resumeAt: const Duration(seconds: 30),
        ),
      );

      final Offset videoArea = tester.getTopLeft(find.byType(PlayerPage)) +
          const Offset(400, 300);
      await tester.flingFrom(videoArea, const Offset(-300, 0), 1200);
      await tester.pumpAndSettle();
      expect(controller.snapshot.value.position, const Duration(seconds: 40));

      await tester.flingFrom(videoArea, const Offset(300, 0), 1200);
      await tester.pumpAndSettle();
      expect(controller.snapshot.value.position, const Duration(seconds: 30));
    });

    testWidgets('长按 2x 倍速，松开恢复', (WidgetTester tester) async {
      final FakePlayerController controller = FakePlayerController();

      await pumpMediaPage(
        tester,
        PlayerPage(
          controller: controller,
          source: buildSource(),
          chapterId: 'ep-1',
        ),
      );

      await tester.longPressAt(
        tester.getTopLeft(find.byType(PlayerPage)) + const Offset(400, 300),
      );
      await tester.pumpAndSettle();

      expect(controller.calls, contains('speed:2.0'));
      expect(controller.calls, contains('speed:1.0'));
    });

    testWidgets('画质 / 字幕 / 倍速菜单都走抽象层', (WidgetTester tester) async {
      final FakePlayerController controller = FakePlayerController();

      await pumpMediaPage(
        tester,
        PlayerPage(
          controller: controller,
          source: buildSource(),
          chapterId: 'ep-1',
        ),
      );

      await tester.tap(find.byTooltip('画质'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1080p').last);
      await tester.pumpAndSettle();
      expect(controller.calls, contains('quality:1080p'));

      await tester.tap(find.byTooltip('字幕'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('中文').last);
      await tester.pumpAndSettle();
      expect(controller.calls, contains('subtitle:中文'));

      await tester.tap(find.byTooltip('倍速'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1.5x').last);
      await tester.pumpAndSettle();
      expect(controller.calls, contains('speed:1.5'));
    });

    testWidgets('下一集回调', (WidgetTester tester) async {
      final FakePlayerController controller = FakePlayerController();
      int nextCalls = 0;

      await pumpMediaPage(
        tester,
        PlayerPage(
          controller: controller,
          source: buildSource(),
          chapterId: 'ep-1',
          onNextEpisode: () => nextCalls += 1,
        ),
      );

      await tester.tap(find.text('下一集'));
      await tester.pumpAndSettle();
      expect(nextCalls, 1);
    });
  });
}
