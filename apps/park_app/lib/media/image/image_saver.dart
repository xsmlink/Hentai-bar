import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 把一张图存到应用文件目录（`.../files/gallery`），返回可读路径。
///
/// 说明：不写相册（Android 11+ 需要额外媒体权限/MediaStore），存应用目录最稳；
/// 路径会回给界面显示，用户可用文件管理器到 `Android/data/com.park.park_app/files/gallery` 找到。
class ImageSaver {
  ImageSaver({this.client});

  final HttpClient? client;

  Future<String> save({
    required String url,
    Map<String, String>? headers,
    required String fileName,
  }) async {
    final Directory base = await getApplicationDocumentsDirectory();
    final Directory dir = Directory('${base.path}/gallery');
    if (!dir.existsSync()) dir.createSync(recursive: true);

    final HttpClient http = client ?? (HttpClient()..connectionTimeout = const Duration(seconds: 15));
    try {
      final HttpClientRequest req = await http.getUrl(Uri.parse(url));
      headers?.forEach((String k, String v) => req.headers.set(k, v));
      final HttpClientResponse res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('保存失败：HTTP ${res.statusCode}');
      }
      final File file = File('${dir.path}/$fileName');
      final IOSink sink = file.openWrite();
      await res.pipe(sink);
      return file.path;
    } finally {
      if (client == null) http.close(force: true);
    }
  }
}
