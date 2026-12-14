/// 书架仓库的 drift 实现：收藏在 `park_data.favorites`，最近阅读在
/// `kv(ns='app.reading')`（见 `reading_records.dart` 的说明）。
library;

import 'package:park_data/park_data.dart';
import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/library_entry.dart';
import '../../domain/repositories/library_repository.dart';
import 'reading_records.dart';
import 'work_mapping.dart';

class DriftLibraryRepository implements LibraryRepository {
  /// [db] 由外部注入（生产是磁盘库，测试是 `NativeDatabase.memory()`）；
  /// [clock] 只影响写入的 `updated_at` / `created_at`，测试可注入固定值。
  DriftLibraryRepository(ParkDatabase db, {int Function()? clock})
      : this._(db, ParkDao(db, clock: clock));

  DriftLibraryRepository._(ParkDatabase db, this._dao)
      : _records = ReadingRecordStore(db, dao: _dao);

  final ParkDao _dao;
  final ReadingRecordStore _records;

  @override
  Future<List<LibraryEntry>> favorites() async {
    final List<FavoriteEntry> favorites = await _dao.listFavorites();
    final Map<String, ReadingRecord> records = await _recordIndex();
    return <LibraryEntry>[
      for (final FavoriteEntry entry in favorites)
        _entryOf(
          entry.work,
          favorite: true,
          record: records[_recordKey(entry.work.sourceId, entry.work.remoteId)],
          groupId: entry.favorite.groupId,
        ),
    ];
  }

  @override
  Future<List<LibraryEntry>> recent({int limit = 20}) async {
    final List<ReadingRecord> records = await _records.all();
    final Set<String> favoriteKeys = <String>{
      for (final FavoriteEntry favorite in await _dao.listFavorites())
        _recordKey(favorite.work.sourceId, favorite.work.remoteId),
    };
    final List<LibraryEntry> entries = <LibraryEntry>[];
    for (final ReadingRecord record in records) {
      if (entries.length >= limit) break;
      final WorkRow? work =
          await _dao.getWorkByRemote(record.sourceId, record.remoteId);
      // 作品行被删（例如清过 works）时不冒充一条假作品，直接跳过。
      if (work == null) continue;
      entries.add(_entryOf(
        work,
        favorite: favoriteKeys.contains(_recordKey(record.sourceId, record.remoteId)),
        record: record,
      ));
    }
    return entries;
  }

  @override
  Future<LibraryEntry?> find(LibraryKey key) async {
    final WorkRow? work = await _dao.getWorkByRemote(key.sourceId, key.workId);
    if (work == null) return null;
    final bool favorite = await _dao.isFavorite(work.id);
    final ReadingRecord? record = await _records.read(key.sourceId, key.workId);
    return _entryOf(work, favorite: favorite, record: record);
  }

  @override
  Future<void> remember(String sourceId, Work work) async {
    await _dao.upsertWork(workUpsertOf(work, sourceId: sourceId));
  }

  @override
  Future<void> setFavorite(LibraryKey key, {required bool favorite}) async {
    final WorkRow? work = await _dao.getWorkByRemote(key.sourceId, key.workId);
    // 没有这部作品就没有可收藏的对象（与假仓库「找不到就返回」一致，不抛）。
    if (work == null) return;
    if (favorite) {
      await _dao.favorite(work.id);
    } else {
      await _dao.unfavorite(work.id);
    }
  }

  LibraryEntry _entryOf(
    WorkRow row, {
    required bool favorite,
    ReadingRecord? record,
    String? groupId,
  }) {
    return LibraryEntry(
      sourceId: row.sourceId,
      work: workFromRow(row),
      favorite: favorite,
      lastReadAt: record?.updatedAt,
      progressLabel: record?.chapterTitle,
      groupId: groupId,
    );
  }

  @override
  Future<List<String>> groups() async {
    final List<FavoriteEntry> favorites = await _dao.listFavorites();
    final List<String> out = <String>[];
    for (final FavoriteEntry entry in favorites) {
      final String? g = entry.favorite.groupId;
      if (g != null && g.isNotEmpty && !out.contains(g)) out.add(g);
    }
    return out;
  }

  @override
  Future<void> setGroup(LibraryKey key, String? groupId) async {
    final WorkRow? row = await _dao.getWorkByRemote(key.sourceId, key.workId);
    if (row == null) {
      throw StateError('作品不在库里：${key.sourceId}/${key.workId}');
    }
    // 复用 favorite 的 upsert：只改分组，created_at 会被刷新（可接受，排序不依赖它）
    await _dao.favorite(row.id, groupId: (groupId == null || groupId.isEmpty) ? null : groupId);
  }

  Future<Map<String, ReadingRecord>> _recordIndex() async {
    final List<ReadingRecord> records = await _records.all();
    return <String, ReadingRecord>{
      for (final ReadingRecord record in records)
        _recordKey(record.sourceId, record.remoteId): record,
    };
  }

  String _recordKey(String sourceId, String remoteId) => '$sourceId|$remoteId';
}
