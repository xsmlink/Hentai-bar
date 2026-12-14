import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:park_app/data/download/download_transport.dart';
import 'package:park_app/data/drift/drift_settings_repository.dart';
import 'package:park_app/data/drift/park_data_repositories.dart';
import 'package:park_app/domain/models/app_settings.dart';
import 'package:park_app/domain/models/library_entry.dart';
import 'package:park_app/domain/models/reading_progress.dart';

import 'support.dart';

/// 备份 / 恢复：走 `park_data.exportBackup/importBackup`，导出 → 导入空库 → 再导出 diff 为空。
void main() {
  configureDriftForTests();

  late Directory temp;

  setUp(() async {
    temp = await createTempDir('backup');
  });

  tearDown(() async {
    await deleteTempDir(temp);
  });

  ParkDataRepositories open(String name, {int Function()? clock}) {
    final Directory root = Directory('${temp.path}/$name');
    return ParkDataRepositories.inMemory(
      downloadDir: Directory('${root.path}/downloads'),
      transport: FakeDownloadTransport(),
      backupDir: Directory('${root.path}/backup'),
      cacheDir: Directory('${root.path}/cache'),
      clock: clock ?? fixedClock,
    );
  }

  File backupFile(ParkDataRepositories repos, String name) =>
      File('${temp.path}/$name/backup/$kDefaultBackupFileName');

  Future<void> seedSource(ParkDataRepositories repos) async {
    await repos.db.customStatement(
      'INSERT INTO sources (id, name, version, api_version, media_kind, enabled, installed_at, updated_at) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      <Object?>[kSourceId, '我的 NAS 库', '1.2.0', 1, 'comic,novel', 1, kFixedClockMs, kFixedClockMs],
    );
  }

  Future<void> seedData(ParkDataRepositories repos, {int shiftMs = 0}) async {
    await seedSource(repos);
    await repos.progress.record(progressOf(
      updatedAt: fixedDateTime(plusMs: shiftMs),
    ));
    await repos.library.setFavorite(
      const LibraryKey(sourceId: kSourceId, workId: 'w-mist-harbor'),
      favorite: true,
    );
    await repos.settings.save(const AppSettings(
      accent: AccentId.tealInk,
      fontSize: FontSizePreset.small,
      wifiOnlyDownloads: false,
    ));
  }

  test('导出 → 导入空库 → 再导出：两份备份文件逐字节相等', () async {
    final ParkDataRepositories deviceA = open('a');
    addTearDown(deviceA.close);
    await seedData(deviceA);

    final DateTime atA = await deviceA.settings.createBackup();
    final String jsonA = await backupFile(deviceA, 'a').readAsString();
    expect(atA, fixedDateTime());
    expect(jsonA, contains('"version":1'));

    // 设备 B：空库，把 A 的备份文件放进去（模拟 E6 同步只推这一个文件）。
    final ParkDataRepositories deviceB = open('b');
    addTearDown(deviceB.close);
    await backupFile(deviceB, 'b').parent.create(recursive: true);
    await backupFile(deviceB, 'b').writeAsString(jsonA);

    final AppSettings restored = await deviceB.settings.restoreBackup();
    expect(restored.accent, AccentId.tealInk);
    expect(restored.wifiOnlyDownloads, isFalse);

    final List<LibraryEntry> favorites = await deviceB.library.favorites();
    expect(favorites.map((LibraryEntry e) => e.work.id), <String>['w-mist-harbor']);
    expect(favorites.single.favorite, isTrue);

    final List<ReadingProgress> history = await deviceB.progress.history();
    expect(history, hasLength(1));
    expect(history.single.chapterTitle, '第 3 章 潮汐线');
    expect(history.single.fraction, closeTo(0.42, 1e-9));

    await deviceB.settings.createBackup();
    final String jsonB = await backupFile(deviceB, 'b').readAsString();
    expect(jsonB, jsonA, reason: 'diff 必须为空（含阅读记录）');
  });

  test('备份文件里没有 cookie / token / 密码', () async {
    final ParkDataRepositories device = open('creds');
    addTearDown(device.close);
    await seedData(device);
    await device.db.customStatement(
      "INSERT INTO kv (ns, key, value, updated_at) VALUES "
      "('setting', 'webdavPassword', 'SECRET-PASS', 1), "
      "('setting', 'authToken', 'SECRET-TOKEN', 1), "
      "('setting', 'cookieJar', 'SECRET-COOKIE', 1)",
    );

    await device.settings.createBackup();
    final String json = await backupFile(device, 'creds').readAsString();

    expect(json, isNot(contains('SECRET')));
    expect(json.toLowerCase(), isNot(contains('cookie')));
    expect(json.toLowerCase(), isNot(contains('token')));
    expect(json.toLowerCase(), isNot(contains('password')));
    expect(json, contains('tealInk'), reason: '正常设置仍要在备份里');
  });

  test('旧备份不覆盖本机更新的进度', () async {
    final ParkDataRepositories deviceA = open('a');
    addTearDown(deviceA.close);
    await seedData(deviceA);

    // 另一台设备备份了 1 分钟前的进度。
    final ParkDataRepositories old = open('old', clock: () => kFixedClockMs - 60000);
    addTearDown(old.close);
    await seedData(old, shiftMs: -60000);
    await old.settings.createBackup();

    await backupFile(deviceA, 'a').parent.create(recursive: true);
    await backupFile(deviceA, 'a')
        .writeAsString(await backupFile(old, 'old').readAsString());

    await deviceA.settings.restoreBackup();

    final List<ReadingProgress> history = await deviceA.progress.history();
    expect(history.single.updatedAt, fixedDateTime(),
        reason: '本机更晚的记录必须保留');
    expect(history.single.fraction, closeTo(0.42, 1e-9));
  });

  test('没有备份文件时恢复会明确报错', () async {
    final ParkDataRepositories device = open('empty');
    addTearDown(device.close);

    expect(await device.settings.lastBackupAt(), isNull);
    expect(device.settings.restoreBackup(), throwsA(isA<StateError>()));
  });

  test('lastBackupAt 在备份后非空，且新实例读得到', () async {
    final ParkDataRepositories device = open('stamp');
    await seedData(device);
    expect(await device.settings.lastBackupAt(), isNull);

    await device.settings.createBackup();
    expect(await device.settings.lastBackupAt(), fixedDateTime());

    // 新实例（同一份库）仍读得到。
    final DriftSettingsRepository again = DriftSettingsRepository(
      device.db,
      backupDir: Directory('${temp.path}/stamp/backup'),
      clock: fixedClock,
    );
    expect(await again.lastBackupAt(), fixedDateTime());
    await device.close();
  });

  test('备份 JSON 形状正确（冻结的六个键）', () async {
    final ParkDataRepositories device = open('shape');
    addTearDown(device.close);
    await seedData(device);
    await device.settings.createBackup();

    final Map<String, Object?> decoded = jsonDecode(
      await backupFile(device, 'shape').readAsString(),
    ) as Map<String, Object?>;
    expect(decoded.keys.toList(),
        <String>['version', 'exportedAt', 'sources', 'favorites', 'progress', 'settings']);
    expect(decoded['version'], 1);
  });
}
