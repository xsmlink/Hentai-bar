/// `bridge.crypto` 的纯 Dart 摘要实现（`SPEC.md` 6）。
///
/// 为什么不用 `crypto` 包：契约只允许 `dev_dependencies: test`，运行时不许新增第三方
/// 依赖。这里自带 MD5 / SHA-1 / SHA-256 / SHA-512 与 HMAC。
///
/// 目标平台是 Dart VM（Android 手机）：SHA-512 的 64 位运算依赖 VM 的 int 回绕语义，
/// 不在 Web 上运行（契约的引擎是 Node 子进程 / WebView，本文件只服务宿主）。
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// 冻结的算法名（小写）。别名在 [normalizeAlgorithm] 里收敛。
const List<String> kSupportedDigests = <String>['md5', 'sha1', 'sha256', 'sha512'];

/// 把 `SHA-256` / `sha_256` 之类的写法收敛成 [kSupportedDigests] 里的名字。
String? normalizeAlgorithm(String algorithm) {
  final String key = algorithm.toLowerCase().replaceAll(RegExp(r'[-_\s]'), '');
  return kSupportedDigests.contains(key) ? key : null;
}

/// 摘要与 HMAC 入口。
abstract final class Digests {
  /// 摘要的 hex 字符串（小写）。
  ///
  /// 未知算法返回 `null`，由桥翻成 `E_INTERNAL`。
  static String? digestHex(String algorithm, String text) {
    final String? name = normalizeAlgorithm(algorithm);
    if (name == null) return null;
    return _hex(_digest(name, utf8.encode(text)));
  }

  /// HMAC 的 hex 字符串（小写）。
  static String? hmacHex(String algorithm, String key, String text) {
    final String? name = normalizeAlgorithm(algorithm);
    if (name == null) return null;
    return _hex(_hmac(name, utf8.encode(key), utf8.encode(text)));
  }

  static Uint8List _digest(String name, List<int> bytes) => switch (name) {
        'md5' => _md5(bytes),
        'sha1' => _sha1(bytes),
        'sha256' => _sha256(bytes),
        'sha512' => _sha512(bytes),
        _ => throw StateError('unsupported digest $name'),
      };

  static Uint8List _hmac(String name, List<int> key, List<int> message) {
    final int blockSize = name == 'sha512' ? 128 : 64;
    List<int> normalizedKey = key;
    if (normalizedKey.length > blockSize) {
      normalizedKey = _digest(name, normalizedKey);
    }
    final Uint8List pad = Uint8List(blockSize)..setRange(0, normalizedKey.length, normalizedKey);
    final Uint8List inner = Uint8List(blockSize + message.length);
    final Uint8List outer = Uint8List(blockSize + 32 + 32);
    for (int i = 0; i < blockSize; i++) {
      inner[i] = pad[i] ^ 0x36;
    }
    inner.setRange(blockSize, inner.length, message);
    final Uint8List innerHash = _digest(name, inner);
    for (int i = 0; i < blockSize; i++) {
      outer[i] = pad[i] ^ 0x5c;
    }
    outer.setRange(blockSize, blockSize + innerHash.length, innerHash);
    return _digest(name, outer.sublist(0, blockSize + innerHash.length));
  }

  static String _hex(List<int> bytes) {
    final StringBuffer buffer = StringBuffer();
    for (final int byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}

// --- 填充 -----------------------------------------------------------------

Uint8List _pad(List<int> message, int blockSize, int lengthBytes,
    {bool littleEndianLength = false}) {
  final int msgLen = message.length;
  final int rem = (msgLen + 1 + lengthBytes) % blockSize;
  final int zeros = rem == 0 ? 0 : blockSize - rem;
  final int total = msgLen + 1 + zeros + lengthBytes;
  final Uint8List out = Uint8List(total);
  out.setRange(0, msgLen, message);
  out[msgLen] = 0x80;
  final BigInt bits = BigInt.from(msgLen) * BigInt.from(8);
  for (int i = 0; i < lengthBytes; i++) {
    final int position = total - lengthBytes + i;
    final int shift = 8 * (littleEndianLength ? i : lengthBytes - 1 - i);
    out[position] = (bits >> shift).toInt() & 0xff;
  }
  return out;
}

int _rotl32(int value, int shift) {
  final int v = value & 0xffffffff;
  return ((v << shift) | (v >> (32 - shift))) & 0xffffffff;
}

int _rotr32(int value, int shift) {
  final int v = value & 0xffffffff;
  return ((v >> shift) | (v << (32 - shift))) & 0xffffffff;
}

int _rotr64(int value, int shift) =>
    ((value >>> shift) | (value << (64 - shift)));

// --- MD5 ------------------------------------------------------------------

final List<int> _md5K = List<int>.generate(
  64,
  (int i) => (math.sin(i + 1).abs() * 4294967296.0).floor() & 0xffffffff,
  growable: false,
);

const List<int> _md5Shifts = <int>[
  7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
  5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
  4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
  6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
];

Uint8List _md5(List<int> message) {
  final Uint8List data = _pad(message, 64, 8, littleEndianLength: true);
  int a0 = 0x67452301;
  int b0 = 0xefcdab89;
  int c0 = 0x98badcfe;
  int d0 = 0x10325476;
  final List<int> m = List<int>.filled(16, 0);
  for (int offset = 0; offset < data.length; offset += 64) {
    for (int i = 0; i < 16; i++) {
      final int o = offset + i * 4;
      m[i] = (data[o] |
              (data[o + 1] << 8) |
              (data[o + 2] << 16) |
              (data[o + 3] << 24)) &
          0xffffffff;
    }
    int a = a0;
    int b = b0;
    int c = c0;
    int d = d0;
    for (int i = 0; i < 64; i++) {
      int f;
      int g;
      if (i < 16) {
        f = (b & c) | (~b & d);
        g = i;
      } else if (i < 32) {
        f = (d & b) | (~d & c);
        g = (5 * i + 1) % 16;
      } else if (i < 48) {
        f = b ^ c ^ d;
        g = (3 * i + 5) % 16;
      } else {
        f = c ^ (b | (~d & 0xffffffff));
        g = (7 * i) % 16;
      }
      final int tmp = d;
      d = c;
      c = b;
      final int sum = (a + f + _md5K[i] + m[g]) & 0xffffffff;
      b = (b + _rotl32(sum, _md5Shifts[i])) & 0xffffffff;
      a = tmp;
    }
    a0 = (a0 + a) & 0xffffffff;
    b0 = (b0 + b) & 0xffffffff;
    c0 = (c0 + c) & 0xffffffff;
    d0 = (d0 + d) & 0xffffffff;
  }
  final Uint8List out = Uint8List(16);
  final List<int> words = <int>[a0, b0, c0, d0];
  for (int i = 0; i < 4; i++) {
    out[i * 4] = words[i] & 0xff;
    out[i * 4 + 1] = (words[i] >> 8) & 0xff;
    out[i * 4 + 2] = (words[i] >> 16) & 0xff;
    out[i * 4 + 3] = (words[i] >> 24) & 0xff;
  }
  return out;
}

// --- SHA-1 ----------------------------------------------------------------

Uint8List _sha1(List<int> message) {
  final Uint8List data = _pad(message, 64, 8);
  int h0 = 0x67452301;
  int h1 = 0xefcdab89;
  int h2 = 0x98badcfe;
  int h3 = 0x10325476;
  int h4 = 0xc3d2e1f0;
  final List<int> w = List<int>.filled(80, 0);
  for (int offset = 0; offset < data.length; offset += 64) {
    for (int i = 0; i < 16; i++) {
      final int o = offset + i * 4;
      w[i] = (data[o] << 24) |
          (data[o + 1] << 16) |
          (data[o + 2] << 8) |
          data[o + 3];
    }
    for (int i = 16; i < 80; i++) {
      w[i] = _rotl32(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1);
    }
    int a = h0;
    int b = h1;
    int c = h2;
    int d = h3;
    int e = h4;
    for (int i = 0; i < 80; i++) {
      int f;
      int k;
      if (i < 20) {
        f = (b & c) | (~b & d);
        k = 0x5a827999;
      } else if (i < 40) {
        f = b ^ c ^ d;
        k = 0x6ed9eba1;
      } else if (i < 60) {
        f = (b & c) | (b & d) | (c & d);
        k = 0x8f1bbcdc;
      } else {
        f = b ^ c ^ d;
        k = 0xca62c1d6;
      }
      final int temp = (_rotl32(a, 5) + f + e + k + w[i]) & 0xffffffff;
      e = d;
      d = c;
      c = _rotl32(b, 30);
      b = a;
      a = temp;
    }
    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
  }
  final Uint8List out = Uint8List(20);
  final List<int> words = <int>[h0, h1, h2, h3, h4];
  for (int i = 0; i < 5; i++) {
    out[i * 4] = (words[i] >> 24) & 0xff;
    out[i * 4 + 1] = (words[i] >> 16) & 0xff;
    out[i * 4 + 2] = (words[i] >> 8) & 0xff;
    out[i * 4 + 3] = words[i] & 0xff;
  }
  return out;
}

// --- SHA-256 --------------------------------------------------------------

/// 前 [count] 个素数。
List<int> _primes(int count) {
  final List<int> primes = <int>[];
  int candidate = 2;
  while (primes.length < count) {
    bool prime = true;
    for (final int p in primes) {
      if (p * p > candidate) break;
      if (candidate % p == 0) {
        prime = false;
        break;
      }
    }
    if (prime) primes.add(candidate);
    candidate += 1;
  }
  return primes;
}

/// `floor(sqrt(n))`（整数精确）。
BigInt _isqrt(BigInt n) {
  if (n < BigInt.two) return n;
  BigInt x = BigInt.one << ((n.bitLength + 1) ~/ 2);
  while (true) {
    final BigInt y = (x + n ~/ x) >> 1;
    if (y >= x) return x;
    x = y;
  }
}

/// `floor(cbrt(n))`（整数精确）。
BigInt _icbrt(BigInt n) {
  if (n < BigInt.two) return n;
  BigInt x = BigInt.one << ((n.bitLength + 2) ~/ 3);
  while (true) {
    final BigInt y = (x * BigInt.two + n ~/ (x * x)) ~/ BigInt.from(3);
    if (y >= x) return x;
    x = y;
  }
}

/// `2^63` / `2^64`：把 BigInt 折成有符号 64 位用。
final BigInt _two63 = BigInt.one << 63;
final BigInt _two64 = BigInt.one << 64;
final BigInt _mask64Big = _two64 - BigInt.one;

/// BigInt → 有符号 64 位 int。
///
/// 不能直接用 `BigInt.toInt()`：它在超出范围时**钳制**到 `2^63-1`（不是回绕），
/// 会把 SHA-512 的轮常数算错。
int _low64(BigInt value) {
  final BigInt masked = value & _mask64Big;
  if (masked >= _two63) return (masked - _two64).toInt();
  return masked.toInt();
}

/// SHA-256 的 64 个轮常数：`floor(frac(cbrt(prime_i)) * 2^32)`。
final List<int> _k256 = List<int>.unmodifiable(
  _primes(64)
      .map((int p) => (_icbrt(BigInt.from(p) << 96) & BigInt.from(0xffffffff))
          .toInt())
      .toList(),
);

/// SHA-512 的 80 个轮常数：`floor(frac(cbrt(prime_i)) * 2^64)`。
final List<int> _k512 = List<int>.unmodifiable(
  _primes(80)
      .map((int p) => _low64(_icbrt(BigInt.from(p) << 192)))
      .toList(),
);

/// SHA-256 初值：`floor(frac(sqrt(prime_i)) * 2^32)`。
final List<int> _h256 = List<int>.unmodifiable(
  _primes(8)
      .map((int p) => (_isqrt(BigInt.from(p) << 64) & BigInt.from(0xffffffff))
          .toInt())
      .toList(),
);

/// SHA-512 初值：`floor(frac(sqrt(prime_i)) * 2^64)`。
final List<int> _h512 = List<int>.unmodifiable(
  _primes(8).map((int p) => _low64(_isqrt(BigInt.from(p) << 128))).toList(),
);

Uint8List _sha256(List<int> message) {
  final Uint8List data = _pad(message, 64, 8);
  final List<int> h = List<int>.of(_h256);
  final List<int> w = List<int>.filled(64, 0);
  for (int offset = 0; offset < data.length; offset += 64) {
    for (int i = 0; i < 16; i++) {
      final int o = offset + i * 4;
      w[i] = (data[o] << 24) |
          (data[o + 1] << 16) |
          (data[o + 2] << 8) |
          data[o + 3];
    }
    for (int i = 16; i < 64; i++) {
      final int s0 = _rotr32(w[i - 15], 7) ^ _rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final int s1 = _rotr32(w[i - 2], 17) ^ _rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    int a = h[0];
    int b = h[1];
    int c = h[2];
    int d = h[3];
    int e = h[4];
    int f = h[5];
    int g = h[6];
    int hh = h[7];
    for (int i = 0; i < 64; i++) {
      final int s1 = _rotr32(e, 6) ^ _rotr32(e, 11) ^ _rotr32(e, 25);
      final int ch = (e & f) ^ (~e & g);
      final int t1 = (hh + s1 + ch + _k256[i] + w[i]) & 0xffffffff;
      final int s0 = _rotr32(a, 2) ^ _rotr32(a, 13) ^ _rotr32(a, 22);
      final int maj = (a & b) ^ (a & c) ^ (b & c);
      final int t2 = (s0 + maj) & 0xffffffff;
      hh = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }
    h[0] = (h[0] + a) & 0xffffffff;
    h[1] = (h[1] + b) & 0xffffffff;
    h[2] = (h[2] + c) & 0xffffffff;
    h[3] = (h[3] + d) & 0xffffffff;
    h[4] = (h[4] + e) & 0xffffffff;
    h[5] = (h[5] + f) & 0xffffffff;
    h[6] = (h[6] + g) & 0xffffffff;
    h[7] = (h[7] + hh) & 0xffffffff;
  }
  final Uint8List out = Uint8List(32);
  for (int i = 0; i < 8; i++) {
    out[i * 4] = (h[i] >> 24) & 0xff;
    out[i * 4 + 1] = (h[i] >> 16) & 0xff;
    out[i * 4 + 2] = (h[i] >> 8) & 0xff;
    out[i * 4 + 3] = h[i] & 0xff;
  }
  return out;
}

// --- SHA-512 --------------------------------------------------------------

int _rotr64Safe(int value, int shift) => _rotr64(value, shift);

Uint8List _sha512(List<int> message) {
  final Uint8List data = _pad(message, 128, 16);
  final List<int> h = List<int>.of(_h512);
  final List<int> w = List<int>.filled(80, 0);
  for (int offset = 0; offset < data.length; offset += 128) {
    for (int i = 0; i < 16; i++) {
      int word = 0;
      for (int j = 0; j < 8; j++) {
        word = (word << 8) | data[offset + i * 8 + j];
      }
      w[i] = word;
    }
    for (int i = 16; i < 80; i++) {
      final int s0 = _rotr64Safe(w[i - 15], 1) ^
          _rotr64Safe(w[i - 15], 8) ^
          (w[i - 15] >>> 7);
      final int s1 = _rotr64Safe(w[i - 2], 19) ^
          _rotr64Safe(w[i - 2], 61) ^
          (w[i - 2] >>> 6);
      w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    int a = h[0];
    int b = h[1];
    int c = h[2];
    int d = h[3];
    int e = h[4];
    int f = h[5];
    int g = h[6];
    int hh = h[7];
    for (int i = 0; i < 80; i++) {
      final int s1 = _rotr64Safe(e, 14) ^ _rotr64Safe(e, 18) ^ _rotr64Safe(e, 41);
      final int ch = (e & f) ^ (~e & g);
      final int t1 = hh + s1 + ch + _k512[i] + w[i];
      final int s0 = _rotr64Safe(a, 28) ^ _rotr64Safe(a, 34) ^ _rotr64Safe(a, 39);
      final int maj = (a & b) ^ (a & c) ^ (b & c);
      final int t2 = s0 + maj;
      hh = g;
      g = f;
      f = e;
      e = d + t1;
      d = c;
      c = b;
      b = a;
      a = t1 + t2;
    }
    h[0] += a;
    h[1] += b;
    h[2] += c;
    h[3] += d;
    h[4] += e;
    h[5] += f;
    h[6] += g;
    h[7] += hh;
  }
  final Uint8List out = Uint8List(64);
  for (int i = 0; i < 8; i++) {
    for (int j = 0; j < 8; j++) {
      out[i * 8 + j] = (h[i] >>> (56 - 8 * j)) & 0xff;
    }
  }
  return out;
}
