import 'package:park_protocol/park_protocol.dart';
import 'package:test/test.dart';

void main() {
  group('错误码表（冻结）', () {
    test('十个码齐全且字符串正确', () {
      expect(kFrozenErrorCodes, <String>{
        'E_NETWORK',
        'E_TIMEOUT',
        'E_BLOCKED',
        'E_AUTH',
        'E_NOTFOUND',
        'E_PARSE',
        'E_LIMIT',
        'E_HOST',
        'E_UNSUPPORTED',
        'E_INTERNAL',
      });
    });

    test('retryable 由宿主按码判定', () {
      expect(ErrorCode.network.retryable, isTrue);
      expect(ErrorCode.timeout.retryable, isTrue);
      expect(ErrorCode.blocked.retryable, isTrue);
      for (final ErrorCode c in <ErrorCode>[
        ErrorCode.auth,
        ErrorCode.notfound,
        ErrorCode.parse,
        ErrorCode.limit,
        ErrorCode.host,
        ErrorCode.unsupported,
        ErrorCode.internal,
      ]) {
        expect(c.retryable, isFalse, reason: c.wire);
      }
    });

    test('未知码不落进冻结表', () {
      expect(ErrorCode.byWire('E_WHATEVER'), isNull);
      expect(ErrorCode.coerce('E_WHATEVER'), ErrorCode.internal);
    });
  });

  group('错误对象形状', () {
    test('五个字段齐全，retryable 来自错误码', () {
      final ParkError e = ParkError(ErrorCode.blocked, '源拒绝访问', sourceKey: 'io.example.nas', method: 'feed');
      expect(e.toJson(), <String, Object?>{
        'code': 'E_BLOCKED',
        'sourceKey': 'io.example.nas',
        'method': 'feed',
        'message': '源拒绝访问',
        'retryable': true,
      });
    });

    test('插件传来的 retryable 被宿主覆盖', () {
      final ParkError e = ParkError.fromJson(<String, Object?>{
        'code': 'E_AUTH',
        'message': '请登录',
        'retryable': true,
      });
      expect(e.code, ErrorCode.auth);
      expect(e.retryable, isFalse);
    });

    test('message 截到 120 字，空白压平', () {
      final ParkError e = ParkError(ErrorCode.internal, 'a\n\nb ${'x' * 200}');
      expect(e.message.runes.length, 120);
      expect(e.message.contains('\n'), isFalse);
    });

    test('畸形错误对象降级为 E_INTERNAL', () {
      expect(ParkError.fromJson('boom').code, ErrorCode.internal);
      expect(ParkError.fromJson(<String, Object?>{'code': 'E_WEIRD', 'message': 'x'}).code,
          ErrorCode.internal);
    });

    test('哪些错误计入熔断', () {
      expect(ParkError(ErrorCode.internal, 'x').countsTowardBreaker, isTrue);
      expect(ParkError(ErrorCode.network, 'x').countsTowardBreaker, isTrue);
      expect(ParkError(ErrorCode.notfound, 'x').countsTowardBreaker, isFalse);
      expect(ParkError(ErrorCode.host, 'x').countsTowardBreaker, isFalse);
    });
  });
}
