/// 1×1 透明 PNG 的原始字节（magic 正确、可被标准解码器打开）。
library;

import 'dart:convert';
import 'dart:typed_data';

/// 89 50 4E 47 ... —— 标准 1×1 RGBA PNG，70 字节。
final Uint8List kPng1x1 = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
  'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);
