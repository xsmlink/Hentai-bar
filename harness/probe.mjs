#!/usr/bin/env node
/**
 * harness/probe.mjs —— 自检脚本（零 npm 依赖）。
 *
 * 它同时扮演两个角色：
 *   1. 起一个 mock-server（`--port 0` 随机端口），把真实地址写进插件 store 的 `baseUrl`；
 *   2. 扮演宿主进程，用 NDJSON 跟 `harness/engine.js` 交换 load / invoke / bridge / bridgeResult。
 *
 * 用途：load 一个插件 → 调两次 feed → 打印 items 与 next，用来判断引擎壳、插件、
 * fixture 数据三者是否仍然对齐（不连任何真实站点）。
 *
 * 用法：
 *   node harness/probe.mjs fixtures/plugins/com.demo.comic
 *   node harness/probe.mjs fixtures/plugins/com.demo.multi --kind novel
 *   node harness/probe.mjs fixtures/plugins/com.demo.comic --port 8790
 *   node harness/probe.mjs fixtures/plugins/com.demo.comic --inject '{"fail":"403"}'
 */

import { spawn } from 'node:child_process';
import http from 'node:http';
import path from 'node:path';
import { createInterface } from 'node:readline';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..');
const DART = process.env.DART || 'dart';

function parseArgs(argv) {
  const out = { plugin: 'fixtures/plugins/com.demo.comic', port: 0, kind: '', inject: null };
  const rest = [];
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--port' && i + 1 < argv.length) {
      out.port = Number(argv[i + 1]);
      i += 1;
    } else if (arg === '--kind' && i + 1 < argv.length) {
      out.kind = String(argv[i + 1]);
      i += 1;
    } else if (arg === '--inject' && i + 1 < argv.length) {
      out.inject = JSON.parse(argv[i + 1]);
      i += 1;
    } else if (arg.startsWith('--')) {
      throw new Error('unknown flag: ' + arg);
    } else {
      rest.push(arg);
    }
  }
  if (rest.length > 0) out.plugin = rest[0];
  return out;
}

function startMockServer(port) {
  return new Promise((resolve, reject) => {
    const child = spawn(DART, ['run', 'bin/server.dart', '--port', String(port)], {
      cwd: path.join(REPO, 'fixtures', 'mock-server'),
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    const timer = setTimeout(() => reject(new Error('mock-server 启动超时（60s）')), 60000);
    let buffered = '';
    createInterface({ input: child.stdout }).on('line', (line) => {
      buffered += line + '\n';
      const hit = line.match(/listening on (http:\/\/\S+)/);
      if (hit) {
        clearTimeout(timer);
        resolve({ child, baseUrl: hit[1] });
      }
    });
    child.stderr.on('data', (chunk) => process.stderr.write('[mock-server] ' + chunk));
    child.on('exit', (code) => {
      clearTimeout(timer);
      reject(new Error('mock-server 提前退出（code=' + code + '）\n' + buffered));
    });
  });
}

/** 极简 HTTP GET/POST，只给 probe 自己用（宿主侧 HTTP 的真实实现属于 park_runtime）。 */
function httpRequest({ url, method, headers, body, timeoutMs }) {
  return new Promise((resolve, reject) => {
    let target;
    try {
      target = new URL(url);
    } catch (err) {
      reject(Object.assign(new Error('bad url: ' + url), { code: 'E_HOST' }));
      return;
    }
    const request = http.request(
      {
        hostname: target.hostname,
        port: target.port || 80,
        path: target.pathname + target.search,
        method: method || 'GET',
        headers: headers || {},
        timeout: timeoutMs || 15000,
      },
      (response) => {
        const chunks = [];
        response.on('data', (chunk) => chunks.push(chunk));
        response.on('end', () => {
          const flat = {};
          for (const [key, value] of Object.entries(response.headers)) {
            flat[key] = Array.isArray(value) ? value.join(',') : String(value);
          }
          resolve({
            status: response.statusCode,
            headers: flat,
            text: Buffer.concat(chunks).toString('utf8'),
          });
        });
      }
    );
    request.on('timeout', () => request.destroy(new Error('request timeout')));
    request.on('error', (err) => reject(Object.assign(err, { code: 'E_NETWORK' })));
    if (body !== undefined && body !== null) request.write(String(body));
    request.end();
  });
}

/** 宿主侧实现：引擎转过来的每一个 bridge 调用都在这里落地。 */
class EngineHost {
  constructor() {
    this.child = spawn(process.execPath, [path.join(HERE, 'engine.js')], {
      stdio: ['pipe', 'pipe', 'pipe'],
    });
    this.store = new Map();
    this.logs = [];
    this.waiters = new Map();
    createInterface({ input: this.child.stdout }).on('line', (line) => this.onLine(line));
    this.child.stderr.on('data', (chunk) => process.stderr.write('[engine] ' + chunk));
  }

  send(message) {
    this.child.stdin.write(JSON.stringify(message) + '\n');
  }

  onLine(line) {
    let message;
    try {
      message = JSON.parse(line);
    } catch (err) {
      process.stderr.write('[probe] 无法解析引擎输出: ' + line + '\n');
      return;
    }
    if (message.t === 'bridge') {
      void this.onBridge(message);
      return;
    }
    if (message.t === 'loaded') {
      const loaded = this.waiters.get('loaded');
      if (loaded) {
        this.waiters.delete('loaded');
        loaded(message);
      }
      return;
    }
    const waiter = this.waiters.get(String(message.rid));
    if (waiter) {
      this.waiters.delete(String(message.rid));
      waiter(message);
    }
  }

  async onBridge(message) {
    try {
      const result = await this.callBridge(message.api, message.args || {});
      this.send({ t: 'bridgeResult', rid: message.rid, ok: true, result: result });
    } catch (err) {
      this.send({
        t: 'bridgeResult',
        rid: message.rid,
        ok: false,
        error: { code: err.code || 'E_HOST', message: String(err.message || err) },
      });
    }
  }

  async callBridge(api, args) {
    switch (api) {
      case 'fetch': {
        const host = new URL(String(args.url)).hostname;
        if (host !== '127.0.0.1' && host !== 'localhost') {
          throw Object.assign(new Error('host not in source.json hosts: ' + host), { code: 'E_HOST' });
        }
        return httpRequest({
          url: String(args.url),
          method: args.method,
          headers: args.headers,
          body: args.body,
          timeoutMs: args.timeoutMs,
        });
      }
      case 'store.get':
        return this.store.has(String(args.key)) ? this.store.get(String(args.key)) : null;
      case 'store.set':
        this.store.set(String(args.key), args.value === undefined ? null : args.value);
        return true;
      case 'store.remove':
        this.store.delete(String(args.key));
        return true;
      case 'log.write':
        this.logs.push({ level: args.level, msg: args.msg });
        return null;
      case 'auth.openLogin':
        throw Object.assign(new Error('probe 不提供登录界面'), { code: 'E_UNSUPPORTED' });
      case 'auth.status':
        return { loggedIn: false };
      case 'now':
        return Date.now();
      default:
        throw Object.assign(new Error('unknown bridge api: ' + api), { code: 'E_UNSUPPORTED' });
    }
  }

  wait(key, timeoutMs = 60000) {
    return new Promise((resolve) => {
      const timer = setTimeout(() => {
        this.waiters.delete(String(key));
        resolve(null);
      }, timeoutMs);
      this.waiters.set(String(key), (message) => {
        clearTimeout(timer);
        resolve(message);
      });
    });
  }

  async load(dir) {
    const answer = this.wait('loaded');
    this.send({ t: 'load', dir: path.resolve(dir) });
    return answer;
  }

  async invoke(rid, method, params, timeoutMs = 30000) {
    const answer = this.wait(rid);
    this.send({ t: 'invoke', rid: rid, method: method, params: params, timeoutMs: timeoutMs });
    return answer;
  }

  dispose() {
    try {
      this.send({ t: 'dispose' });
      this.child.stdin.end();
    } catch (err) {
      /* ignore */
    }
    setTimeout(() => {
      try {
        this.child.kill('SIGKILL');
      } catch (err) {
        /* ignore */
      }
    }, 500).unref();
  }
}

function showFeed(label, answer) {
  if (!answer) {
    console.log(label + ': 没有收到 result（引擎超时或退出）');
    return false;
  }
  if (answer.ok !== true) {
    const code = answer.error ? answer.error.code : '?';
    const message = answer.error ? answer.error.message : '';
    console.log(label + ': ERROR ' + code + ' — ' + message);
    return false;
  }
  const data = answer.data || {};
  const items = Array.isArray(data.items) ? data.items : [];
  console.log(label + ': items=' + items.length + ' next=' + JSON.stringify(data.next));
  for (const item of items) {
    console.log('  - ' + item.id + '  ' + item.title + '  [' + item.mediaKind + ']');
  }
  return true;
}

async function main() {
  const options = parseArgs(process.argv.slice(2));
  const pluginDir = path.resolve(REPO, options.plugin);
  const server = await startMockServer(options.port);
  console.log('[probe] mock-server ' + server.baseUrl);
  console.log('[probe] plugin ' + path.relative(REPO, pluginDir));

  const host = new EngineHost();
  host.store.set('baseUrl', server.baseUrl);
  let exitCode = 0;
  try {
    const loaded = await host.load(pluginDir);
    if (!loaded || loaded.ok !== true) {
      console.log('[probe] load 失败: ' + JSON.stringify(loaded && loaded.error));
      exitCode = 1;
    } else {
      console.log('[probe] loaded ok');
      const filter = {};
      if (options.kind) filter.kind = options.kind;
      if (options.inject) Object.assign(filter, options.inject);

      const page1 = await host.invoke('1', 'feed', { page: 1, filter: filter });
      if (!showFeed('feed page=1', page1)) exitCode = 1;
      const page2 = await host.invoke('2', 'feed', { page: 2, filter: filter });
      if (!showFeed('feed page=2', page2)) exitCode = 1;

      const next1 = page1 && page1.ok ? page1.data.next : null;
      const next2 = page2 && page2.ok ? page2.data.next : 'unset';
      if (next1 !== '2') {
        console.log('[probe] 断言失败：第一页 next 应为 "2"，实际 ' + JSON.stringify(next1));
        exitCode = 1;
      }
      if (next2 !== null) {
        console.log('[probe] 断言失败：第二页 next 应为 null，实际 ' + JSON.stringify(next2));
        exitCode = 1;
      }
    }
  } finally {
    host.dispose();
    server.child.kill('SIGKILL');
  }
  console.log('[probe] ' + (exitCode === 0 ? 'PASS' : 'FAIL'));
  process.exitCode = exitCode;
  // 给子进程一点时间收尸，避免残留。
  setTimeout(() => process.exit(exitCode), 300);
}

main().catch((err) => {
  console.error('[probe] 失败: ' + (err && err.stack ? err.stack : err));
  process.exitCode = 1;
  process.exit(1);
});
