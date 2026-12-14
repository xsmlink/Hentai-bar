import 'player_controller.dart';
import 'video_player_adapter.dart';

/// 按源给的流地址选播放实现：
/// - `http(s)` → 真实播放（[VideoPlayerAdapter]，SPEC 1.1 的 video_player 落地）；
/// - 其它（`synthetic://` 演示流）→ [FakePlayerController]，不碰平台插件，测试与演示可跑。
///
/// 页面只认 [PlayerController] 抽象，换 media_kit 时改这里一处即可。
PlayerController defaultPlayerFor(VideoSource source) {
  final bool playable = source.streams.any((VideoStreamOption s) => s.url.startsWith('http'));
  return playable ? VideoPlayerAdapter() : FakePlayerController();
}
