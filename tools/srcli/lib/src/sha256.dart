/// SHA-256（FIPS 180-4）纯 Dart 实现。
///
/// 不引第三方包：`pack` 需要给 zip 算 sha256（`SPEC.md` 13.2）。
library;

import 'dart:convert';
import 'dart:typed_data';

const int _mask32 = 0xFFFFFFFF;

const List<int> _k = <int>[
  0x428a2f98,
  0x71374491,
  0xb5c0fbcf,
  0xe9b5dba5,
  0x3956c25b,
  0x59f111f1,
  0x923f82a4,
  0xab1c5ed5,
  0xd807aa98,
  0x12835b01,
  0x243185be,
  0x550c7dc3,
  0x72be5d74,
  0x80deb1fe,
  0x9bdc06a7,
  0xc19bf174,
  0xe49b69c1,
  0xefbe4786,
  0x0fc19dc6,
  0x240ca1cc,
  0x2de92c6f,
  0x4a7484aa,
  0x5cb0a9dc,
  0x76f988da,
  0x983e5152,
  0xa831c66d,
  0xb00327c8,
  0xbf597fc7,
  0xc6e00bf3,
  0xd5a79147,
  0x06ca6351,
  0x14292967,
  0x27b70a85,
  0x2e1b2138,
  0x4d2c6dfc,
  0x53380d13,
  0x650a7354,
  0x766a0abb,
  0x81c2c92e,
  0x92722c85,
  0xa2bfe8a1,
  0xa81a664b,
  0xc24b8b70,
  0xc76c51a3,
  0xd192e819,
  0xd6990624,
  0xf40e3585,
  0x106aa070,
  0x19a4c116,
  0x1e376c08,
  0x2748774c,
  0x34b0bcb5,
  0x391c0cb3,
  0x4ed8aa4a,
  0x5b9cca4f,
  0x682e6ff3,
  0x748f82ee,
  0x78a5636f,
  0x84c87814,
  0x8cc70208,
  0x90befffa,
  0xa4506ceb,
  0xbef9a3f7,
  0xc67178f2,
];

int _rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & _mask32;

/// SHA-256 摘要工具。
abstract final class Sha256 {
  /// 对字节序列求摘要，返回 32 字节。
  static Uint8List digest(List<int> data) {
    final int bitLength = data.length * 8;
    final int paddedLength = ((data.length + 9 + 63) ~/ 64) * 64;
    final Uint8List message = Uint8List(paddedLength);
    message.setRange(0, data.length, data);
    message[data.length] = 0x80;
    for (int i = 0; i < 8; i++) {
      message[paddedLength - 1 - i] = (bitLength >> (8 * i)) & 0xFF;
    }

    final Uint32List h = Uint32List.fromList(<int>[
      0x6a09e667,
      0xbb67ae85,
      0x3c6ef372,
      0xa54ff53a,
      0x510e527f,
      0x9b05688c,
      0x1f83d9ab,
      0x5be0cd19,
    ]);
    final Uint32List w = Uint32List(64);

    for (int offset = 0; offset < paddedLength; offset += 64) {
      for (int i = 0; i < 16; i++) {
        final int b = offset + i * 4;
        w[i] = (message[b] << 24) |
            (message[b + 1] << 16) |
            (message[b + 2] << 8) |
            message[b + 3];
      }
      for (int i = 16; i < 64; i++) {
        final int x = w[i - 15];
        final int y = w[i - 2];
        final int s0 = _rotr(x, 7) ^ _rotr(x, 18) ^ (x >> 3);
        final int s1 = _rotr(y, 17) ^ _rotr(y, 19) ^ (y >> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & _mask32;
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
        final int s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final int ch = (e & f) ^ ((~e & _mask32) & g);
        final int t1 = (hh + s1 + ch + _k[i] + w[i]) & _mask32;
        final int s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final int maj = (a & b) ^ (a & c) ^ (b & c);
        final int t2 = (s0 + maj) & _mask32;
        hh = g;
        g = f;
        f = e;
        e = (d + t1) & _mask32;
        d = c;
        c = b;
        b = a;
        a = (t1 + t2) & _mask32;
      }

      h[0] = (h[0] + a) & _mask32;
      h[1] = (h[1] + b) & _mask32;
      h[2] = (h[2] + c) & _mask32;
      h[3] = (h[3] + d) & _mask32;
      h[4] = (h[4] + e) & _mask32;
      h[5] = (h[5] + f) & _mask32;
      h[6] = (h[6] + g) & _mask32;
      h[7] = (h[7] + hh) & _mask32;
    }

    final Uint8List out = Uint8List(32);
    for (int i = 0; i < 8; i++) {
      out[i * 4] = (h[i] >> 24) & 0xFF;
      out[i * 4 + 1] = (h[i] >> 16) & 0xFF;
      out[i * 4 + 2] = (h[i] >> 8) & 0xFF;
      out[i * 4 + 3] = h[i] & 0xFF;
    }
    return out;
  }

  /// 对字节序列求摘要，返回小写 hex。
  static String hexDigest(List<int> data) {
    final StringBuffer sb = StringBuffer();
    for (final int b in digest(data)) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  /// 对 UTF-8 字符串求摘要，返回小写 hex。
  static String hexDigestString(String text) => hexDigest(utf8.encode(text));
}
