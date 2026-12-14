import 'package:park_protocol/park_protocol.dart';
import 'package:test/test.dart';

Map<String, Object?> validManifest() => <String, Object?>{
      'id': 'io.example.nas',
      'name': '我的 NAS 库',
      'version': '1.2.0',
      'apiVersion': 1,
      'mediaKind': <String>['comic', 'novel', 'video'],
      'entry': 'main.js',
      'hosts': <String>['nas.example.lan', 'cdn.example.lan'],
      'capabilities': <String, Object?>{
        'feed': true,
        'search': true,
        'detail': true,
        'chapter': true,
        'auth': <String, Object?>{
          'type': 'token',
          'fields': <Object?>[
            <String, Object?>{'key': 'token', 'label': '访问令牌', 'secret': true},
          ],
        },
        'paging': <String, Object?>{'style': 'cursor'},
      },
      'rateLimit': <String, Object?>{'concurrency': 2, 'minIntervalMs': 200},
      'cache': <String, Object?>{'feedTtlSec': 600, 'detailTtlSec': 3600},
      'permissions': <String>['net', 'store'],
      'minHostVersion': '1.0.0',
    };

void main() {
  group('manifest 合法输入', () {
    test('附录 A 全量示例可解析', () {
      final Manifest m = ManifestParser.parse(validManifest());
      expect(m.id, 'io.example.nas');
      expect(m.name, '我的 NAS 库');
      expect(m.version.toString(), '1.2.0');
      expect(m.apiVersion, 1);
      expect(m.mediaKinds, <MediaKind>[MediaKind.comic, MediaKind.novel, MediaKind.video]);
      expect(m.hosts, <String>['nas.example.lan', 'cdn.example.lan']);
      expect(m.capabilities.feed, isTrue);
      expect(m.capabilities.supports('chapter'), isTrue);
      expect(m.auth?.type, 'token');
      expect(m.auth?.fields.single.secret, isTrue);
      expect(m.rateLimit.concurrency, 2);
      expect(m.cache.feedTtlSec, 600);
      expect(m.permissions, <String>{'net', 'store'});
      expect(m.minHostVersion, const Semver(1, 0, 0));
    });

    test('省略可选字段取默认值', () {
      final Map<String, Object?> json = validManifest()
        ..remove('rateLimit')
        ..remove('cache')
        ..remove('permissions')
        ..remove('auth');
      (json['capabilities']! as Map<String, Object?>).remove('auth');
      final Manifest m = ManifestParser.parse(json);
      expect(m.rateLimit.concurrency, kMaxConcurrencyPerHost);
      expect(m.rateLimit.minIntervalMs, 150);
      expect(m.cache.detailTtlSec, 3600);
      expect(m.permissions, isEmpty);
      expect(m.auth, isNull);
    });

    test('未知字段被忽略并原样保留（前向兼容）', () {
      final Map<String, Object?> json = validManifest()
        ..['futureField'] = <String, Object?>{'a': 1};
      final Manifest m = ManifestParser.parse(json);
      expect(m.raw['futureField'], <String, Object?>{'a': 1});
    });
  });

  group('manifest 非法输入：字段路径要准确', () {
    void expectError(void Function(Map<String, Object?>) mutate, String field) {
      final Map<String, Object?> json = validManifest();
      mutate(json);
      expect(
        () => ManifestParser.parse(json),
        throwsA(isA<ManifestException>().having((ManifestException e) => e.field, 'field', field)),
      );
    }

    test('id 不是反向域名', () {
      expectError((Map<String, Object?> j) => j['id'] = 'My Source', 'id');
    });
    test('id 缺失', () {
      expectError((Map<String, Object?> j) => j.remove('id'), 'id');
    });
    test('name 超过 40 字符', () {
      expectError((Map<String, Object?> j) => j['name'] = 'x' * 41, 'name');
    });
    test('version 不是 semver', () {
      expectError((Map<String, Object?> j) => j['version'] = 'v1', 'version');
    });
    test('apiVersion 不受支持', () {
      expectError((Map<String, Object?> j) => j['apiVersion'] = 2, 'apiVersion');
    });
    test('mediaKind 为空', () {
      expectError((Map<String, Object?> j) => j['mediaKind'] = <String>[], 'mediaKind');
    });
    test('mediaKind 含未知值', () {
      expectError((Map<String, Object?> j) => j['mediaKind'] = <String>['audio'], 'mediaKind[0]');
    });
    test('mediaKind 重复', () {
      expectError(
        (Map<String, Object?> j) => j['mediaKind'] = <String>['comic', 'comic'],
        'mediaKind[1]',
      );
    });
    test('entry 不是 main.js', () {
      expectError((Map<String, Object?> j) => j['entry'] = 'index.js', 'entry');
    });
    test('hosts 带 scheme', () {
      expectError((Map<String, Object?> j) => j['hosts'] = <String>['https://nas.example.lan'], 'hosts[0]');
    });
    test('hosts 带端口', () {
      expectError((Map<String, Object?> j) => j['hosts'] = <String>['nas.example.lan:8080'], 'hosts[0]');
    });
    test('hosts 为空', () {
      expectError((Map<String, Object?> j) => j['hosts'] = <String>[], 'hosts');
    });
    test('capabilities 缺字段', () {
      expectError(
        (Map<String, Object?> j) => (j['capabilities']! as Map<String, Object?>).remove('detail'),
        'capabilities.detail',
      );
    });
    test('capabilities 字段不是 bool', () {
      expectError(
        (Map<String, Object?> j) => (j['capabilities']! as Map<String, Object?>)['feed'] = 'true',
        'capabilities.feed',
      );
    });
    test('rateLimit 并发高于宿主上限（只能调低）', () {
      expectError(
        (Map<String, Object?> j) => j['rateLimit'] = <String, Object?>{'concurrency': 8},
        'rateLimit.concurrency',
      );
    });
    test('rateLimit 间隔低于宿主下限（只能调大）', () {
      expectError(
        (Map<String, Object?> j) => j['rateLimit'] = <String, Object?>{'minIntervalMs': 10},
        'rateLimit.minIntervalMs',
      );
    });
    test('auth.type 不在枚举内', () {
      expectError(
        (Map<String, Object?> j) => j['auth'] = <String, Object?>{'type': 'oauth'},
        'auth.type',
      );
    });
    test('permissions 含未知值', () {
      expectError((Map<String, Object?> j) => j['permissions'] = <String>['root'], 'permissions[0]');
    });
    test('minHostVersion 低于当前宿主版本', () {
      expect(
        () => ManifestParser.parse(
          validManifest()..['minHostVersion'] = '9.0.0',
          options: const ManifestOptions(hostVersion: '1.0.0'),
        ),
        throwsA(isA<ManifestException>()
            .having((ManifestException e) => e.field, 'field', 'minHostVersion')),
      );
    });
  });

  group('semver', () {
    test('解析与比较', () {
      expect(Semver.tryParse('1.2.3')! > const Semver(1, 2, 2), isTrue);
      expect(Semver.tryParse('1.0.0-rc1')! < const Semver(1, 0, 0), isTrue);
      expect(Semver.tryParse('1.2') , isNull);
      expect(Semver.tryParse('1.2.3+build.7')!.toString(), '1.2.3+build.7');
    });
  });
}
