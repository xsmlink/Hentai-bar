/// 设置仓库的 drift 实现：设置存 `kv(ns='setting')`，备份走 `park_data.backup`。
///
/// 备份格式（9.3 冻结）顶层键不变；应用级阅读记录（`ReadingProgress` 的 fraction）
/// 放在 `settings{}` 的保留键 [`kBackupReadingKey`] 里，这样 v1.0 的格式不需要动，
/// 恢复时又能把「读到哪一章、章内多少」一起带回来。导入前会把保留键摘掉，
/// 避免它被当成一条普通设置写进 `kv`。
library;

import 'dart:convert';
import 'dart:io';

import 'package:park_data/park_data.dart';

import '../../domain/models/app_settings.dart';
import '../../domain/repositories/settings_repository.dart';
import 'reading_records.dart';

/// 设置所在的 kv 命名空间（与备份文件里的 `settings{}` 同源）。
const String kSettingsNamespace = 'setting';

/// 整份 `AppSettings` 的 JSON 存在这个键下。
const String kAppSettingsKey = 'app.settings';

/// 上次备份时间（设备本地元数据，不进备份）。
const String kLastBackupKey = 'backup.lastAt';

/// 备份里携带阅读记录的保留键。
const String kBackupReadingKey = 'app.reading';

/// 备份文件默认名。
const String kDefaultBackupFileName = 'park-backup.json';

class DriftSettingsRepository implements SettingsRepository {
  /// [backupDir] / [cacheDir] 由装配层注入（生产是应用私有目录，测试是临时目录）。
  /// 为 `null` 时 `createBackup` / `restoreBackup` / `clearCache` 会明确报错，
  /// 而不是悄悄什么都不做。
  factory DriftSettingsRepository(
    ParkDatabase db, {
    Directory? backupDir,
    Directory? cacheDir,
    String backupFileName = kDefaultBackupFileName,
    int Function()? clock,
  }) {
    final ParkDao dao = ParkDao(db, clock: clock);
    return DriftSettingsRepository._(db, dao, backupDir, cacheDir, backupFileName);
  }

  DriftSettingsRepository._(
    ParkDatabase db,
    this._dao,
    this._backupDir,
    this._cacheDir,
    this.backupFileName,
  ) : _records = ReadingRecordStore(db, dao: _dao);

  final ParkDao _dao;
  final ReadingRecordStore _records;
  final Directory? _backupDir;
  final Directory? _cacheDir;
  final String backupFileName;

  @override
  Future<AppSettings> load() async {
    final String? raw = await _dao.getKv(kSettingsNamespace, kAppSettingsKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map) {
        return AppSettings.fromJson(<String, Object?>{
          for (final MapEntry<Object?, Object?> e in decoded.entries)
            '${e.key}': e.value,
        });
      }
    } on FormatException {
      // 坏 JSON 回落到默认设置（设置页永远能打开）。
    }
    return const AppSettings();
  }

  @override
  Future<void> save(AppSettings settings) async {
    await _dao.putKv(
      kSettingsNamespace,
      kAppSettingsKey,
      jsonEncode(settings.toJson()),
    );
  }

  @override
  String? get backupPath {
    final Directory? dir = _backupDir;
    if (dir == null) return null;
    return '${dir.path}/$backupFileName';
  }

  @override
  Future<DateTime?> lastBackupAt() async {
    final String? raw = await _dao.getKv(kSettingsNamespace, kLastBackupKey);
    // 存 UTC，读回本地时间（UI 直接显示）。
    return raw == null ? null : DateTime.tryParse(raw)?.toLocal();
  }

  @override
  Future<DateTime> createBackup() async {
    final File file = _backupFile();
    final DateTime stamp = DateTime.fromMillisecondsSinceEpoch(_dao.nowMs());

    // 1. 先导冻结格式（sources / favorites / settings），再附加应用级阅读记录。
    final Map<String, Object?> data = await BackupService(_dao).exportBackup();
    final List<ReadingRecord> records = await _records.all();
    final Map<String, Object?> settings = <String, Object?>{
      ..._asStringMap(data['settings']),
    }
      // lastBackupAt 是设备本地元数据，不跟着备份走，否则两台设备来回同步会互相覆盖成抖动。
      ..remove(kLastBackupKey);
    if (records.isNotEmpty) {
      settings[kBackupReadingKey] = jsonEncode(<Object?>[
        for (final ReadingRecord record in records)
          <String, Object?>{
            'sourceId': record.sourceId,
            'remoteId': record.remoteId,
            'chapterTitle': record.chapterTitle,
            'chapterIndex': record.chapterIndex,
            'fraction': record.fraction,
            'updatedAt': record.updatedAt.toUtc().toIso8601String(),
          },
      ]);
    }
    data['settings'] = settings;

    // 2. 原子落盘：先写 .tmp 再 rename（半份备份比没有备份更糟）。
    await file.parent.create(recursive: true);
    final File temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(data), flush: true);
    await temp.rename(file.path);

    // 3. 记时间。
    await _dao.putKv(
      kSettingsNamespace,
      kLastBackupKey,
      stamp.toUtc().toIso8601String(),
      updatedAt: stamp.millisecondsSinceEpoch,
    );
    return stamp;
  }

  @override
  Future<AppSettings> restoreBackupFromFile(String path) async {
    final File file = File(path);
    if (!await file.exists()) {
      throw StateError('备份文件不存在：$path');
    }
    final Object? decoded = jsonDecode(await file.readAsString());
    await BackupService(_dao).importBackup(decoded);
    return load();
  }

  @override
  Future<AppSettings> restoreBackup() async {
    final File file = _backupFile();
    if (!await file.exists()) {
      throw StateError('还没有备份文件：${file.path}');
    }
    final Object? decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map) {
      throw const FormatException('备份文件不是 JSON 对象');
    }
    final Map<String, Object?> data = <String, Object?>{
      for (final MapEntry<Object?, Object?> e in decoded.entries) '${e.key}': e.value,
    };

    // 摘出应用级阅读记录，别让它变成一条普通设置。
    final Map<String, Object?> settings = <String, Object?>{
      ..._asStringMap(data['settings']),
    };
    final List<ReadingRecord> records = _decodeRecords(settings.remove(kBackupReadingKey));
    data['settings'] = settings;

    await BackupService(_dao).importBackup(data);
    if (records.isNotEmpty) {
      await _records.writeAll(records);
    }

    final DateTime stamp = DateTime.fromMillisecondsSinceEpoch(_dao.nowMs());
    await _dao.putKv(
      kSettingsNamespace,
      kLastBackupKey,
      stamp.toUtc().toIso8601String(),
      updatedAt: stamp.millisecondsSinceEpoch,
    );
    return load();
  }

  @override
  Future<int> clearCache() async {
    final Directory? dir = _cacheDir;
    if (dir == null) {
      throw StateError('没有配置缓存目录，无法清理');
    }
    if (!await dir.exists()) return 0;
    int freed = 0;
    await for (final FileSystemEntity entity in dir.list(recursive: true)) {
      if (entity is File) {
        try {
          freed += await entity.length();
        } on FileSystemException {
          // 统计失败不影响删除，继续算下一个。
        }
      }
    }
    await dir.delete(recursive: true);
    await dir.create(recursive: true);
    return freed;
  }

  File _backupFile() {
    final Directory? dir = _backupDir;
    if (dir == null) {
      throw StateError('没有配置备份目录，无法备份/恢复');
    }
    return File('${dir.path}/$backupFileName');
  }

  Map<String, Object?> _asStringMap(Object? raw) {
    if (raw is Map<String, Object?>) return Map<String, Object?>.of(raw);
    if (raw is Map) {
      return <String, Object?>{
        for (final MapEntry<Object?, Object?> e in raw.entries) '${e.key}': e.value,
      };
    }
    return <String, Object?>{};
  }

  List<ReadingRecord> _decodeRecords(Object? packed) {
    if (packed is! String || packed.isEmpty) return const <ReadingRecord>[];
    Object? decoded;
    try {
      decoded = jsonDecode(packed);
    } on FormatException {
      return const <ReadingRecord>[];
    }
    if (decoded is! List) return const <ReadingRecord>[];
    final List<ReadingRecord> records = <ReadingRecord>[];
    for (final Object? item in decoded) {
      if (item is! Map) continue;
      final ReadingRecord? record = ReadingRecord.tryDecode(jsonEncode(<String, Object?>{
        for (final MapEntry<Object?, Object?> e in item.entries) '${e.key}': e.value,
      }));
      if (record != null) records.add(record);
    }
    return records;
  }
}
