import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:park_protocol/park_protocol.dart';
import 'package:material_ui/material_ui.dart';
import 'package:park_app/app/theme.dart';
import 'package:park_app/domain/models/app_settings.dart';
import 'package:park_app/domain/models/library_entry.dart';
import 'package:park_app/domain/repositories/library_repository.dart';
import 'package:park_app/ui/pages/shelf_page.dart';

import 'support/harness.dart';

/// 永远失败的仓库：验证「错误态显示人话 + 重试，且不泄露错误码」。
class _BrokenLibraryRepository implements LibraryRepository {
  int calls = 0;

  Never _fail() {
    calls += 1;
    throw StateError('E_INTERNAL simulated');
  }

  @override
  Future<List<LibraryEntry>> favorites() async => _fail();

  @override
  Future<List<LibraryEntry>> recent({int limit = 20}) async =>
      <LibraryEntry>[];

  @override
  Future<LibraryEntry?> find(LibraryKey key) async => null;

  @override
  Future<void> setFavorite(LibraryKey key, {required bool favorite}) async =>
      _fail();

  @override
  Future<void> remember(String sourceId, Work work) async => _fail();

  @override
  Future<List<String>> groups() async => <String>[];

  @override
  Future<void> setGroup(LibraryKey key, String? groupId) async => _fail();
}

void main() {
  testWidgets('错误态：显示人话与重试，不暴露错误码', (WidgetTester tester) async {
    final _BrokenLibraryRepository broken = _BrokenLibraryRepository();
    useTallSurface(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: fastOverrides(library: broken),
        child: MaterialApp(
          theme: buildParkTheme(
            accent: AccentId.indigo,
            brightness: Brightness.dark,
          ),
          home: const ShelfPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 人话 + 重试按钮。
    expect(find.textContaining('稍后重试'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    // 不泄露错误码 / 异常类型。
    expect(find.textContaining('E_'), findsNothing);
    expect(find.textContaining('StateError'), findsNothing);

    final int before = broken.calls;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(broken.calls, greaterThan(before));
  });
}
