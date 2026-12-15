import '../app/providers.dart' show ShelfSort;
import 'models/library_entry.dart';

/// 收藏列表排序（纯函数，页面与测试共用）。
///
/// - [ShelfSort.recent]：最近阅读在前，没读过的排后面；
/// - [ShelfSort.title]：按标题升序。
List<LibraryEntry> sortShelfEntries(List<LibraryEntry> entries, ShelfSort sort) {
  final List<LibraryEntry> out = List<LibraryEntry>.of(entries);
  if (sort == ShelfSort.title) {
    out.sort((LibraryEntry a, LibraryEntry b) => a.work.title.compareTo(b.work.title));
    return out;
  }
  out.sort((LibraryEntry a, LibraryEntry b) {
    final DateTime? ta = a.lastReadAt;
    final DateTime? tb = b.lastReadAt;
    if (ta == null && tb == null) return 0;
    if (ta == null) return 1;
    if (tb == null) return -1;
    return tb.compareTo(ta);
  });
  return out;
}
