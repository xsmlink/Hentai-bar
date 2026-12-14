import 'package:flutter_test/flutter_test.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/media/video/default_player.dart';
import 'package:park_app/media/video/player_controller.dart';
import 'package:park_app/media/video/video_player_adapter.dart';

VideoSource sourceWith(List<VideoStream> streams) =>
    VideoSource.fromChapter(title: '第 1 集', streams: streams);

void main() {
  test('http(s) 流 → 真实播放器（video_player 适配器）', () {
    final PlayerController controller = defaultPlayerFor(sourceWith(<VideoStream>[
      const VideoStream(url: 'https://example.invalid/a.m3u8', type: 'hls'),
    ]));
    expect(controller, isA<VideoPlayerAdapter>());
  });

  test('演示流（synthetic://）→ 假控制器，不碰平台插件', () {
    final PlayerController controller = defaultPlayerFor(sourceWith(<VideoStream>[
      const VideoStream(url: 'synthetic://video/master.m3u8', type: 'hls'),
    ]));
    expect(controller, isA<FakePlayerController>());
  });

  test('多流里只要有一条 http，就走真实播放器', () {
    final PlayerController controller = defaultPlayerFor(sourceWith(<VideoStream>[
      const VideoStream(url: 'synthetic://a', type: 'mp4'),
      const VideoStream(url: 'http://127.0.0.1:8787/b.mp4', type: 'mp4'),
    ]));
    expect(controller, isA<VideoPlayerAdapter>());
  });
}
