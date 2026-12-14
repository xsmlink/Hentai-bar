import 'package:flutter_test/flutter_test.dart';
import 'package:park_protocol/park_protocol.dart';

import 'package:park_app/runtime/source_diagnostics.dart';

void main() {
  test('状态：未用过 idle，成功 ok，出错 error', () {
    final SourceDiagnostics d = SourceDiagnostics();
    expect(d.statusOf('a'), 'idle');

    d.host('a', 'nas.example.lan');
    d.log('a', '装载成功');
    expect(d.statusOf('a'), 'ok');

    d.error('a', ParkError(ErrorCode.timeout, '请求超时'));
    expect(d.statusOf('a'), 'error');
    expect(d.entry('a').lastErrorCode, 'E_TIMEOUT');
    expect(d.entry('a').lastError, '请求超时');
  });

  test('访问过的域去重；clear 清空', () {
    final SourceDiagnostics d = SourceDiagnostics();
    d.host('a', 'x.example.lan');
    d.host('a', 'x.example.lan');
    d.host('a', 'y.example.lan');
    expect(d.entry('a').hosts, <String>{'x.example.lan', 'y.example.lan'});
    d.clear('a');
    expect(d.statusOf('a'), 'idle');
    expect(d.entry('a').hosts, isEmpty);
  });

  test('日志环形上限 50，保留最新', () {
    final SourceDiagnostics d = SourceDiagnostics();
    for (int i = 0; i < 60; i++) {
      d.log('a', 'line $i');
    }
    final SourceDiagnosticsEntry e = d.entry('a');
    expect(e.logs.length, 50);
    expect(e.logs.last, 'line 59');
    expect(e.logs.first, 'line 10');
  });

  test('变更会通知监听者（页面据此刷新）', () {
    final SourceDiagnostics d = SourceDiagnostics();
    int notified = 0;
    d.addListener(() => notified += 1);
    d.log('a', 'x');
    d.host('a', 'h');
    d.error('a', ParkError(ErrorCode.network, '断了'));
    expect(notified, greaterThanOrEqualTo(3));
  });
}
