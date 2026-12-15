import 'package:flutter_test/flutter_test.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/app/providers.dart' show ShelfSort;
import 'package:park_app/domain/models/library_entry.dart';
import 'package:park_app/domain/shelf_sort.dart';

LibraryEntry _e(String title, {DateTime? readAt}) => LibraryEntry(
      sourceId: 's',
      work: Work(id: title, title: title, tags: const <String>[], mediaKind: MediaKind.comic),
      favorite: true,
      lastReadAt: readAt,
    );

void main() {
  test('按标题：字母序', () {
    final List<LibraryEntry> out = sortShelfEntries(
      <LibraryEntry>[_e('c'), _e('a'), _e('b')],
      ShelfSort.title,
    );
    expect(out.map((LibraryEntry e) => e.work.title), <String>['a', 'b', 'c']);
  });

  test('最近阅读：读过的在前，没读过的垫底', () {
    final List<LibraryEntry> out = sortShelfEntries(
      <LibraryEntry>[
        _e('old', readAt: DateTime(2026, 1, 1)),
        _e('never'),
        _e('new', readAt: DateTime(2026, 6, 1)),
      ],
      ShelfSort.recent,
    );
    expect(out.map((LibraryEntry e) => e.work.title), <String>['new', 'old', 'never']);
  });
}
