import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:park_protocol/park_protocol.dart';

import 'image_decoder.dart';

/// 真实解码器：按 URL 下载（带源给的 headers）→ `instantiateImageCodec` 解码成位图。
///
/// 与合成解码器的区别只有一处：它给出 [DecodedImage.raster]，页面因此能真的画出图。
/// 失败按协议错误码上抛（`E_NETWORK` / `E_TIMEOUT` / `E_PARSE`），由阅读器转成人话。
class NetworkImageDecoder implements ImageDecoder {
  NetworkImageDecoder({this.timeout = const Duration(seconds: 15), this.client});

  final Duration timeout;
  final HttpClient? client;

  @override
  Future<DecodedImage> decode(ImageDecodeRequest request) async {
    final Uri uri = Uri.tryParse(request.url) ?? Uri();
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw ParkError(ErrorCode.parse, '不是可下载的图片地址：${request.url}');
    }
    final HttpClient http = client ?? (HttpClient()..connectionTimeout = timeout);
    try {
      final HttpClientRequest req = await http.getUrl(uri);
      request.headers?.forEach((String k, String v) => req.headers.set(k, v));
      final HttpClientResponse res = await req.close().timeout(timeout);
      if (res.statusCode != 200) {
        throw ParkError(ErrorCode.network, '图片下载失败：HTTP ${res.statusCode}');
      }
      final Uint8List bytes = await _readAll(res).timeout(timeout);
      if (bytes.isEmpty) {
        throw ParkError(ErrorCode.parse, '图片是空的：${request.url}');
      }
      final ui.Codec codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: request.targetWidth,
      );
      final ui.FrameInfo frame = await codec.getNextFrame();
      final ui.Image image = frame.image;
      return DecodedImage(
        width: image.width,
        height: image.height,
        // 解码后 RGBA 占用；阅读器用它守「单图 80 MB」红线
        bytes: image.width * image.height * 4,
        raster: image,
      );
    } on ParkError {
      rethrow;
    } on TimeoutException {
      throw ParkError(ErrorCode.timeout, '图片下载超时（${timeout.inSeconds}s）');
    } on SocketException catch (e) {
      throw ParkError(ErrorCode.network, '图片下载失败：${e.message}');
    } catch (e) {
      throw ParkError(ErrorCode.parse, '图片解码失败：$e');
    } finally {
      if (client == null) http.close(force: true);
    }
  }

  Future<Uint8List> _readAll(HttpClientResponse res) async {
    final BytesBuilder builder = BytesBuilder(copy: false);
    await for (final List<int> chunk in res) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }
}
