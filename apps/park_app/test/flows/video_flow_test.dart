import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/app/park_app.dart';
import 'package:park_app/app/repository_providers.dart';
import 'package:park_app/data/fake/fake_watch_list_repository.dart';
import 'package:park_app/domain/models/watch_list.dart';
import 'package:park_app/ui/pages/player_page.dart';
import 'package:park_app/ui/pages/video_detail_page.dart';

import '../support/harness.dart';

/// 视频作为一等媒体的真实操作路径：
/// 发现 → 视频详情（选集网格 + 续播标签）→ 播放器 → 返回。
void main() {
  testWidgets('视频：详情是选集式，带续播标签，能进播放器并返回', (WidgetTester tester) async {
    useTallSurface(tester);
    final FakeWatchListRepository watchList = FakeWatchListRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          ...fastOverrides(),
          watchListRepositoryProvider.overrideWithValue(watchList),
        ],
        child: const ParkApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 发现页打开演示库里的视频作品
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('发现')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('山与海之间').first);
    await tester.pumpAndSettle();

    // 进的是选集式详情，不是漫画的章节列表
    expect(find.byType(VideoDetailPage), findsOneWidget);
    expect(find.text('章节 · 3'), findsNothing);
    expect(find.text('选集 · 3'), findsOneWidget);

    // 种子里有「第 2 集 12:34」的续播 → 主按钮显示续播
    expect(
      find.text('继续播放 第 2 集 · 12:34'),
      findsOneWidget,
      reason: '观看记录应驱动主按钮文案',
    );
    // 选集是数字方块（照播放页截图）：1 / 2 / 3 都能点到
    expect(find.byKey(const ValueKey<String>('episode-video-1-c1')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('episode-video-1-c2')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('episode-video-1-c3')), findsOneWidget);
    // 当前集（第 2 集）反色高亮：方块里的数字文字用 surface 色
    final Material currentCell = tester.widget<Material>(
      find.ancestor(
        of: find.byKey(const ValueKey<String>('episode-video-1-c2')),
        matching: find.byType(Material),
      ).first,
    );
    final Material otherCell = tester.widget<Material>(
      find.ancestor(
        of: find.byKey(const ValueKey<String>('episode-video-1-c1')),
        matching: find.byType(Material),
      ).first,
    );
    expect(currentCell.color, isNot(otherCell.color), reason: '当前集应与其它集颜色不同');
    // 快捷入口与下载钮都在
    expect(find.text('稍后观看'), findsWidgets);
    expect(find.byTooltip('下载'), findsOneWidget);

    // 点主按钮进播放器
    await tester.tap(find.byKey(const ValueKey<String>('video-primary-play')));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerPage), findsOneWidget);

    // 播放页自带返回键（路由层的悬浮返回只在漫画阅读器显示，避免重复）
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(VideoDetailPage), findsOneWidget);
  });

  test('formatDuration 覆盖边界', () {
    expect(formatDuration(0), '00:00');
    expect(formatDuration(59), '00:59');
    expect(formatDuration(60), '01:00');
    expect(formatDuration(3600), '1:00:00');
    expect(formatDuration(3661), '1:01:01');
    expect(formatDuration(-5), '00:00');
  });

  test('WatchEntry 的进度语义：比例、看完判定、稍后观看', () {
    const Work work = Work(id: 'w', title: 't', tags: <String>[], mediaKind: MediaKind.video);
    final DateTime now = DateTime(2026, 12, 14);
    WatchEntry entry({int pos = 0, int? dur, bool later = false}) => WatchEntry(
          sourceId: 's',
          work: work,
          chapterId: 'c',
          chapterTitle: 't',
          chapterIndex: 1,
          positionSec: pos,
          durationSec: dur,
          updatedAt: now,
          laterOnly: later,
        );

    expect(entry(dur: null).fraction, isNull);
    expect(entry(pos: 0, dur: 100).fraction, 0.0);
    expect(entry(pos: 50, dur: 100).fraction, 0.5);
    expect(entry(pos: 500, dur: 100).fraction, 1.0, reason: '超长进度夹到 1');
    expect(entry(pos: 95, dur: 100).finished, isTrue);
    expect(entry(pos: 94, dur: 100).finished, isFalse);
    expect(entry(pos: 95, dur: null).finished, isFalse, reason: '没时长不判看完');
    expect(entry(later: true).laterOnly, isTrue);
    expect(entry().laterOnly, isFalse);
  });
}
