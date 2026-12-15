import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/app/providers.dart';
import 'package:park_app/data/fake/fake_subscriptions_repository.dart';
import 'package:park_app/domain/models/content_session.dart';
import 'package:park_app/domain/models/subscription.dart';
import 'package:park_app/app/theme.dart';
import 'package:park_app/domain/models/app_settings.dart';
import 'package:park_app/ui/pages/subscriptions_page.dart';

import '../support/harness.dart';

Work _work(String id) => Work(id: id, title: '作品 $id', tags: const <String>[], mediaKind: MediaKind.comic);

Subscription _sub(String id, {int count = 3, bool update = false}) => Subscription(
      sourceId: 'src',
      work: _work(id),
      chapterCount: count,
      latestTitle: '第 $count 话',
      checkedAt: DateTime(2026, 12, 15),
      hasUpdate: update,
    );

/// 假内容会话：详情固定返回 [chapters] 章，用来驱动「检查更新」。
class _Session implements ContentSession {
  _Session(this.chapters);
  final int chapters;

  @override
  Future<WorkDetail> loadDetail(String sourceId, String workId) async => WorkDetail(
        sourceId: sourceId,
        work: _work(workId),
        chapters: <Chapter>[
          for (int i = 1; i <= chapters; i++)
            Chapter(id: '$workId-c$i', title: '第 $i 话', index: i),
        ],
      );

  @override
  Future<ChapterContent> loadChapter(String sourceId, String chapterId) async =>
      throw UnimplementedError();

  @override
  Future<List<Work>> feed(String sourceId, {String? cursor}) async => const <Work>[];

  @override
  Future<List<Work>> search(String sourceId, String query, {int page = 1}) async =>
      const <Work>[];
}

Widget _page(FakeSubscriptionsRepository repo, {ContentSession? session, VoidCallback? onOpen}) =>
    ProviderScope(
      overrides: <Override>[
        subscriptionsRepositoryProvider.overrideWithValue(repo),
        if (session != null) contentSessionProvider.overrideWithValue(session),
      ],
      child: MaterialApp(
        theme: buildParkTheme(accent: AccentId.indigo, brightness: Brightness.dark),
        home: Scaffold(body: SubscriptionsPage(onOpenWork: onOpen == null ? null : (Subscription s) => onOpen())),
      ),
    );

void main() {
  testWidgets('空态：提示去详情关注', (WidgetTester tester) async {
    useTallSurface(tester);
    await tester.pumpWidget(_page(FakeSubscriptionsRepository(latency: Duration.zero)));
    await tester.pumpAndSettle();
    expect(find.textContaining('还没有订阅'), findsOneWidget);
  });

  testWidgets('列表显示订阅与「有新章」标记', (WidgetTester tester) async {
    useTallSurface(tester);
    await tester.pumpWidget(_page(FakeSubscriptionsRepository(
      latency: Duration.zero,
      initial: <Subscription>[_sub('a', update: true), _sub('b')],
    )));
    await tester.pumpAndSettle();
    expect(find.text('作品 a'), findsOneWidget);
    expect(find.textContaining('有新章'), findsWidgets);
    expect(find.textContaining('已是最新'), findsOneWidget);
    expect(find.textContaining('1 部有新章'), findsOneWidget);
  });

  testWidgets('取消订阅会从列表移除', (WidgetTester tester) async {
    useTallSurface(tester);
    final FakeSubscriptionsRepository repo = FakeSubscriptionsRepository(
      latency: Duration.zero,
      initial: <Subscription>[_sub('a')],
    );
    await tester.pumpWidget(_page(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('取消订阅'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('unfollow:src/a'));
    expect(find.textContaining('还没有订阅'), findsOneWidget);
  });

  testWidgets('检查更新：章节变多 → 标记有新章并提示数量', (WidgetTester tester) async {
    useTallSurface(tester);
    final FakeSubscriptionsRepository repo = FakeSubscriptionsRepository(
      latency: Duration.zero,
      initial: <Subscription>[_sub('a', count: 3)],
    );
    await tester.pumpWidget(_page(repo, session: _Session(5)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('check-updates')));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 部有新章'), findsWidgets);
    expect(find.textContaining('第 5 话'), findsWidgets);
  });
}
