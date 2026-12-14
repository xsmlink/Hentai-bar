/// CRC-32（IEEE 802.3，zip 用的那个）。
///
/// 自己算，不引第三方包：stored 模式 zip 只需要一个正确校验值。
library;

import 'dart:typed_data';

final Uint32List _table = _buildTable();

Uint32List _buildTable() {
  final Uint32List table = Uint32List(256);
  for (int i = 0; i < 256; i++) {
    int c = i;
    for (int k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1);
    }
    table[i] = c;
  }
  return table;
}

/// 计算字节序列的 CRC-32（返回无符号 32 位整数）。
int crc32(List<int> bytes) {
  int c = 0xFFFFFFFF;
  for (final int b in bytes) {
    c = _table[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}
