import 'dart:io';

import 'package:drift/native.dart';
import 'package:park_data/park_data.dart';
import 'package:park_runtime/park_runtime.dart';
import 'package:test/test.dart';

import 'support/drift_test_config.dart';

/// `DriftHostPreferencePersistence` 验收（`SPEC.md` 7.2「当前域」落盘）。
void main() {
  configureDriftForTests();

  late Directory dir;
  late String path;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('park_data_host_');
    path = '${dir.path}/park.sqlite';
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<ParkDatabase> open() async {
    final ParkDatabase db = ParkDatabase(NativeDatabase(File(path)));
    await db.readUserVersion();
    return db;
  }

  test('save → 新实例（新链接）load 读回同一个域', () async {
    final ParkDatabase first = await open();
    final DriftHostPreferencePersistence writer =
        DriftHostPreferencePersistence(ParkDao(first, clock: () => 1));
    await writer.save('io.example.nas', 'cdn2.example.com');
    expect(await writer.load('io.example.nas'), 'cdn2.example.com');
    await first.close();

    final ParkDatabase second = await open();
    addTearDown(second.close);
    final DriftHostPreferencePersistence reader =
        DriftHostPreferencePersistence(ParkDao(second));
    expect(await reader.load('io.example.nas'), 'cdn2.example.com');
  });

  test('按源隔离', () async {
    final ParkDatabase db = await open();
    addTearDown(db.close);
    final DriftHostPreferencePersistence p =
        DriftHostPreferencePersistence(ParkDao(db));

    await p.save('a.source', 'a2.example.com');
    await p.save('b.source', 'b3.example.com');

    expect(await p.load('a.source'), 'a2.example.com');
    expect(await p.load('b.source'), 'b3.example.com');
    expect(await p.load('never.saved'), isNull);
  });

  test('覆盖写只留最后一次', () async {
    final ParkDatabase db = await open();
    addTearDown(db.close);
    final DriftHostPreferencePersistence p =
        DriftHostPreferencePersistence(ParkDao(db));

    await p.save('a.source', 'a1.example.com');
    await p.save('a.source', 'a2.example.com');

    expect(await p.load('a.source'), 'a2.example.com');
    expect(await db.countRows('kv'), 1);
  });

  test('clear 后读回空串（= 没有偏好）', () async {
    final ParkDatabase db = await open();
    addTearDown(db.close);
    final DriftHostPreferencePersistence p =
        DriftHostPreferencePersistence(ParkDao(db));

    await p.save('a.source', 'a1.example.com');
    await p.clear('a.source');
    expect(await p.load('a.source'), '');
  });

  test('接到 HostPreference 上：换域落盘，重启后 hydrate 读回', () async {
    final ParkDatabase first = await open();
    final MemoryHostPreference pref = MemoryHostPreference(
      persistence: DriftHostPreferencePersistence(ParkDao(first)),
    );
    await pref.setCurrent('io.example.nas', 'nas2.example.lan');
    await first.close();

    final ParkDatabase second = await open();
    addTearDown(second.close);
    final MemoryHostPreference revived = MemoryHostPreference(
      persistence: DriftHostPreferencePersistence(ParkDao(second)),
    );
    expect(revived.current('io.example.nas'), isNull);
    await revived.hydrate('io.example.nas');
    expect(revived.current('io.example.nas'), 'nas2.example.lan');
  });
}
