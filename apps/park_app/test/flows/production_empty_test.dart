import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:park_app/app/park_app.dart';
import 'package:park_app/app/providers.dart';
import 'package:park_app/data/catalog/catalog_discovery_repository.dart';
import 'package:park_app/data/fake/demo_content_session.dart';
import 'package:park_app/data/fake/fake_repositories.dart';
import 'package:park_app/domain/models/library_entry.dart';
import 'package:park_app/domain/models/discovery_feed.dart';

import '../support/harness.dart';

/// 生产默认（不再带演示数据）：没有装源 → 发现页是空态，不会出现任何虚构作品。
void main() {
  test('没装源时真实聚合返回空 feed', () async {
    final CatalogDiscoveryRepository repo = CatalogDiscoveryRepository(
      catalog: EmptyCatalogRepository(),
      session: DemoContentSession(),
      library: FakeLibraryRepository(entries: const <LibraryEntry>[], latency: Duration.zero),
    );
    final DiscoveryFeed feed = await repo.feed();
    expect(feed.latest, isEmpty);
    expect(feed.continueReading, isEmpty);
  });

  testWidgets('没装源时发现页显示空态提示，没有演示作品', (WidgetTester tester) async {
    useTallSurface(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        catalogRepositoryProvider.overrideWithValue(EmptyCatalogRepository()),
      ],
      child: const ParkApp(),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('discovery-empty')), findsOneWidget);
    expect(find.text('深空拾荒者'), findsNothing);
    expect(find.text('纸片小镇'), findsNothing);
  });
}
