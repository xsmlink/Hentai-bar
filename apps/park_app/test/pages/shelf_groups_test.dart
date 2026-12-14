import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:park_app/data/fake/fake_repositories.dart';
import 'package:park_app/data/fake/seed_data.dart';
import 'package:park_app/domain/models/library_entry.dart';
import 'package:park_app/ui/pages/shelf_page.dart';

import '../support/harness.dart';

FakeLibraryRepository _repoWithGroups() => FakeLibraryRepository(
      latency: Duration.zero,
      entries: <LibraryEntry>[
        LibraryEntry(
          sourceId: SeedData.comicSource,
          work: SeedData.deepSpace,
          favorite: true,
          groupId: '在追',
        ),
        LibraryEntry(
          sourceId: SeedData.comicSource,
          work: SeedData.paperTown,
          favorite: true,
          groupId: '看完',
        ),
        LibraryEntry(
          sourceId: SeedData.novelSource,
          work: SeedData.mistHarbor,
          favorite: true,
        ),
      ],
    );

void main() {
  test('仓库：groups 去重保序，setGroup 可设可清', () async {
    final FakeLibraryRepository repo = _repoWithGroups();
    expect(await repo.groups(), <String>['在追', '看完']);

    final LibraryKey key =
        LibraryKey(sourceId: SeedData.novelSource, workId: SeedData.mistHarbor.id);
    await repo.setGroup(key, '在追');
    expect(await repo.groups(), <String>['在追', '看完']);
    expect((await repo.find(key))!.groupId, '在追');

    await repo.setGroup(key, null);
    expect((await repo.find(key))!.groupId, isNull);
  });

  testWidgets('书架：分组 chips 过滤收藏；点「在追」只剩该组', (WidgetTester tester) async {
    useTallSurface(tester);
    await pumpParkPage(
      tester,
      const ShelfPage(),
      overrides: fastOverrides(library: _repoWithGroups()),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('group-all')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('group-在追')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('group-在追')));
    await tester.pumpAndSettle();
    expect(find.text('深空拾荒者'), findsOneWidget);
    expect(find.text('纸片小镇'), findsNothing, reason: '别的分组不该出现');
  });

  testWidgets('长按卡片可把收藏移入新分组', (WidgetTester tester) async {
    useTallSurface(tester);
    final FakeLibraryRepository repo = _repoWithGroups();
    await pumpParkPage(
      tester,
      const ShelfPage(),
      overrides: fastOverrides(library: repo),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.text('深空拾荒者'));
    await tester.pumpAndSettle();
    expect(find.text('移动分组'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '追更中');
    await tester.tap(find.widgetWithText(FilledButton, '确定'));
    await tester.pumpAndSettle();

    final LibraryEntry entry = (await repo.find(
      const LibraryKey(sourceId: 'src-demo-comic', workId: 'work-deep-space'),
    ))!;
    expect(entry.groupId, '追更中');
    expect(find.byKey(const ValueKey<String>('group-追更中')), findsOneWidget);
  });
}
