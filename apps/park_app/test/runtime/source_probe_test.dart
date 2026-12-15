import 'package:flutter_test/flutter_test.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/domain/models/content_session.dart';
import 'package:park_app/runtime/source_probe.dart';

class _Session implements ContentSession {
  _Session({this.feedCount = 2, this.chapters = 3, this.failFeed});

  final int feedCount;
  final int chapters;
  final ParkError? failFeed;

  @override
  Future<List<Work>> feed(String sourceId, {String? cursor}) async {
    final ParkError? err = failFeed;
    if (err != null) throw err;
    return <Work>[
      for (int i = 0; i < feedCount; i++)
        Work(id: 'w$i', title: '作品$i', tags: const <String>[], mediaKind: MediaKind.comic),
    ];
  }

  @override
  Future<WorkDetail> loadDetail(String sourceId, String workId) async => WorkDetail(
        sourceId: sourceId,
        work: Work(id: workId, title: '作品0', tags: const <String>[], mediaKind: MediaKind.comic),
        chapters: <Chapter>[
          for (int i = 1; i <= chapters; i++) Chapter(id: '$workId-$i', title: '第 $i 话', index: i),
        ],
      );

  @override
  Future<ChapterContent> loadChapter(String sourceId, String chapterId) async =>
      throw UnimplementedError();

  @override
  Future<List<Work>> search(String sourceId, String query, {int page = 1}) async => const <Work>[];
}

void main() {
  test('自检通过：报 feed 条数、详情标题与章节数', () async {
    final SourceProbeResult r = await SourceProbe(_Session()).run('s');
    expect(r.ok, isTrue);
    expect(r.feedCount, 2);
    expect(r.chapterCount, 3);
    expect(r.summary, contains('自检通过'));
    expect(r.summary, contains('作品0'));
  });

  test('feed 为空 → 失败并给 E_NOTFOUND 人话', () async {
    final SourceProbeResult r = await SourceProbe(_Session(feedCount: 0)).run('s');
    expect(r.ok, isFalse);
    expect(r.errorCode, 'E_NOTFOUND');
    expect(r.summary, contains('feed 是空的'));
  });

  test('源抛协议错误 → 原样带错误码', () async {
    final SourceProbeResult r = await SourceProbe(
      _Session(failFeed: ParkError(ErrorCode.timeout, '请求超时')),
    ).run('s');
    expect(r.ok, isFalse);
    expect(r.errorCode, 'E_TIMEOUT');
    expect(r.summary, contains('请求超时'));
  });

  test('详情没章节也算失败（源能列表但打不开内容）', () async {
    final SourceProbeResult r = await SourceProbe(_Session(chapters: 0)).run('s');
    expect(r.ok, isFalse);
    expect(r.errorMessage, contains('详情里没有章节'));
  });
}
