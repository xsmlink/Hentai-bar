import 'package:flutter_test/flutter_test.dart';
import 'package:park_app/data/fake/fake_repositories.dart';
import 'package:park_app/domain/models/failure_copy.dart';
import 'package:park_app/ui/pages/downloads_page.dart';

import '../support/harness.dart';

void main() {
  testWidgets('下载：三段（进行中 / 已完成 / 失败）都渲染', (WidgetTester tester) async {
    await pumpParkPage(tester, const DownloadsPage());
    await tester.pumpAndSettle();

    expect(find.text('进行中 · 1'), findsOneWidget);
    expect(find.text('已完成 · 1'), findsOneWidget);
    expect(find.text('失败 · 1'), findsOneWidget);
    expect(find.text('第 12 话 静默区'), findsOneWidget);
  });

  testWidgets('下载：暂停与继续', (WidgetTester tester) async {
    await pumpParkPage(tester, const DownloadsPage());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('暂停'));
    await tester.pumpAndSettle();
    expect(find.text('已暂停'), findsOneWidget);
    expect(find.byTooltip('继续'), findsOneWidget);

    await tester.tap(find.byTooltip('继续'));
    await tester.pumpAndSettle();
    expect(find.text('下载中'), findsOneWidget);
  });

  testWidgets('下载：失败任务重试后回到进行中', (WidgetTester tester) async {
    await pumpParkPage(tester, const DownloadsPage());
    await tester.pumpAndSettle();

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(find.text('进行中 · 2'), findsOneWidget);
    expect(find.textContaining('失败 ·'), findsNothing);
  });

  testWidgets('下载：发起下载会新增一条进行中任务', (WidgetTester tester) async {
    await pumpParkPage(tester, const DownloadsPage());
    await tester.pumpAndSettle();

    await tester.tap(find.text('发起下载'));
    await tester.pumpAndSettle();

    expect(find.text('进行中 · 2'), findsOneWidget);
  });

  testWidgets('下载：清理已完成', (WidgetTester tester) async {
    await pumpParkPage(tester, const DownloadsPage());
    await tester.pumpAndSettle();

    await tester.tap(find.text('清理').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('已完成 ·'), findsNothing);
    expect(find.text('进行中 · 1'), findsOneWidget);
  });

  testWidgets('下载：空态', (WidgetTester tester) async {
    await pumpParkPage(
      tester,
      const DownloadsPage(),
      overrides: fastOverrides(
        downloads: FakeDownloadsRepository(
          tasks: const [],
          latency: Duration.zero,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(FailureCopy.emptyDownloads), findsOneWidget);
  });
}
