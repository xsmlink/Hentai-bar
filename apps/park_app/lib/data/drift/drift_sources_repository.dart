/// 已安装源仓库的 drift 实现：读 `park_data.sources`（9.1）。
library;

import 'package:drift/drift.dart';
import 'package:park_data/park_data.dart';
import 'package:park_protocol/park_protocol.dart';

import '../../domain/models/source_entry.dart';
import '../../domain/repositories/sources_repository.dart';

class DriftSourcesRepository implements SourcesRepository {
  DriftSourcesRepository(ParkDatabase db, {int Function()? clock})
      : this._(db, ParkDao(db, clock: clock));

  DriftSourcesRepository._(this._db, this._dao);

  final ParkDatabase _db;
  final ParkDao _dao;

  @override
  Future<List<SourceEntry>> installed() async {
    final List<SourceRow> rows = await (_db.select(_db.sources)
          ..orderBy([(Sources t) => OrderingTerm.asc(t.id)]))
        .get();
    return <SourceEntry>[for (final SourceRow row in rows) _entryOf(row)];
  }

  @override
  Future<SourceEntry?> find(String sourceId) async {
    final SourceRow? row = await (_db.select(_db.sources)
          ..where((Sources t) => t.id.equals(sourceId)))
        .getSingleOrNull();
    return row == null ? null : _entryOf(row);
  }

  @override
  Future<void> setEnabled(String sourceId, {required bool enabled}) async {
    await (_db.update(_db.sources)..where((Sources t) => t.id.equals(sourceId)))
        .write(SourcesCompanion(
      enabled: Value<bool>(enabled),
      updatedAt: Value<int>(_dao.nowMs()),
    ));
  }

  SourceEntry _entryOf(SourceRow row) {
    return SourceEntry(
      id: row.id,
      name: row.name,
      version: row.version,
      apiVersion: row.apiVersion,
      mediaKinds: _kindsOf(row.mediaKind),
      enabled: row.enabled,
      installedAt: DateTime.fromMillisecondsSinceEpoch(row.installedAt),
    );
  }

  List<MediaKind> _kindsOf(String raw) => <MediaKind>[
        for (final String part in raw.split(','))
          if (MediaKind.byWire(part.trim()) case final MediaKind kind) kind,
      ];
}
