/// 最小 zip 写入器（stored 模式，不压缩）。
///
/// 为什么要自己写：`pack` 只需要按 `SPEC.md` 13.1 打一个结构正确的包，
/// 引 `archive` 会是本工具链第二个第三方依赖（协议规定只允许 `park_protocol`）。
/// stored 模式 + 手算 CRC-32 就够了；输出能被 python3 `zipfile` / `unzip` 正常读出。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'crc32.dart';

/// zip 里的一个条目。
class ZipEntry {
  const ZipEntry(this.name, this.bytes, {this.isDirectory = false});

  /// 包内相对路径，用 `/` 分隔，不带前导 `/`。
  final String name;

  final List<int> bytes;

  final bool isDirectory;
}

/// 打好的 zip 字节。
Uint8List buildZip(List<ZipEntry> entries, {DateTime? modified}) {
  final DateTime stamp = modified ?? DateTime.now();
  final int dosTime = _dosTime(stamp);
  final int dosDate = _dosDate(stamp);

  final BytesBuilder body = BytesBuilder(copy: false);
  final List<int> centralExtra = <int>[];
  int localOffset = 0;

  for (final ZipEntry entry in entries) {
    final List<int> nameBytes = utf8.encode(entry.name);
    final List<int> data = entry.isDirectory ? const <int>[] : entry.bytes;
    final int crc = crc32(data);

    final Uint8List local = Uint8List(30 + nameBytes.length + data.length);
    final ByteData header = ByteData.sublistView(local);
    header.setUint32(0, 0x04034b50, Endian.little); // local file header
    header.setUint16(4, 20, Endian.little); // version needed
    header.setUint16(6, 0x0800, Endian.little); // UTF-8 文件名
    header.setUint16(8, 0, Endian.little); // stored
    header.setUint16(10, dosTime, Endian.little);
    header.setUint16(12, dosDate, Endian.little);
    header.setUint32(14, crc, Endian.little);
    header.setUint32(18, data.length, Endian.little);
    header.setUint32(22, data.length, Endian.little);
    header.setUint16(26, nameBytes.length, Endian.little);
    header.setUint16(28, 0, Endian.little); // extra len
    local.setRange(30, 30 + nameBytes.length, nameBytes);
    local.setRange(30 + nameBytes.length, local.length, data);
    body.add(local);

    // 中央目录项
    final Uint8List cd = Uint8List(46 + nameBytes.length);
    final ByteData cdData = ByteData.sublistView(cd);
    cdData.setUint32(0, 0x02014b50, Endian.little);
    cdData.setUint16(4, 20, Endian.little); // version made by
    cdData.setUint16(6, 20, Endian.little); // version needed
    cdData.setUint16(8, 0x0800, Endian.little);
    cdData.setUint16(10, 0, Endian.little);
    cdData.setUint16(12, dosTime, Endian.little);
    cdData.setUint16(14, dosDate, Endian.little);
    cdData.setUint32(16, crc, Endian.little);
    cdData.setUint32(20, data.length, Endian.little);
    cdData.setUint32(24, data.length, Endian.little);
    cdData.setUint16(28, nameBytes.length, Endian.little);
    cdData.setUint16(30, 0, Endian.little); // extra
    cdData.setUint16(32, 0, Endian.little); // comment
    cdData.setUint16(34, 0, Endian.little); // disk start
    cdData.setUint16(36, 0, Endian.little); // internal attrs
    cdData.setUint32(
        38, entry.isDirectory ? 0x10 : 0, Endian.little); // external
    cdData.setUint32(42, localOffset, Endian.little);
    cd.setRange(46, cd.length, nameBytes);
    centralExtra.addAll(cd);

    localOffset += local.length;
  }

  final Uint8List central = Uint8List.fromList(centralExtra);
  final int centralOffset = localOffset;
  final Uint8List end = Uint8List(22);
  final ByteData endData = ByteData.sublistView(end);
  endData.setUint32(0, 0x06054b50, Endian.little); // EOCD
  endData.setUint16(4, 0, Endian.little);
  endData.setUint16(6, 0, Endian.little);
  endData.setUint16(8, entries.length, Endian.little);
  endData.setUint16(10, entries.length, Endian.little);
  endData.setUint32(12, central.length, Endian.little);
  endData.setUint32(16, centralOffset, Endian.little);
  endData.setUint16(20, 0, Endian.little);

  body
    ..add(central)
    ..add(end);
  return body.toBytes();
}

int _dosTime(DateTime t) => (t.hour << 11) | (t.minute << 5) | (t.second ~/ 2);

int _dosDate(DateTime t) {
  final int year = t.year.clamp(1980, 2107);
  return ((year - 1980) << 9) | (t.month << 5) | t.day;
}
