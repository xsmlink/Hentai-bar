#!/usr/bin/env node
'use strict';

/**
 * harness/engine.js —— 桌面 / CI 用的 Node 引擎壳（零 npm 依赖，只用 node: 内置模块）。
 *
 * 按 `docs/contracts/p1-api.md` 第 3 节实现 NDJSON 传输协议：
 *   宿主 → 引擎：{"t":"load","dir":...} / {"t":"invoke","rid","method","params","timeoutMs"}
 *                / {"t":"bridgeResult","rid","ok","result"|"error"} / {"t":"dispose"}
 *   引擎 → 宿主：{"t":"loaded","ok",...} / {"t":"result","rid","ok","data"|"error"}
 *                / {"t":"bridge","rid","api","args"}
 *
 * 沙箱只有四个全局：Source / bridge / console / JSON。
 * fetch / XMLHttpRequest / require / process 不存在；eval 与 Function 被显式置空，
 * 并用 `codeGeneration: { strings: false, wasm: false }` 在 V8 层再关一次字符串代码生成。
 */

const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const crypto = require('node:crypto');
const readline = require('node:readline');

/** SPEC 4.4：错误码字符串冻结，只增不改。 */
const FROZEN_CODES = new Set([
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
]);

const METHODS = new Set(['feed', 'search', 'detail', 'chapter']);
const DIGEST_ALGOS = new Set(['md5', 'sha1', 'sha256', 'sha384', 'sha512']);

/** 当前加载的插件处理函数表；未加载时为 null。 */
let handler = null;
let bridgeSeq = 0;
/** rid → {resolve, reject}，等待宿主回 bridgeResult。 */
const pending = new Map();

// ---------------------------------------------------------------------------
// 输出与错误
// ---------------------------------------------------------------------------

function send(message) {
  process.stdout.write(JSON.stringify(message) + '\n');
}

function makeError(code, message) {
  const err = new Error(message);
  err.code = code;
  return err;
}

/** 栈首行：错误摘要统一用它，保证 message 一行、可日志化。 */
function stackHead(err) {
  if (err && typeof err.stack === 'string' && err.stack.length > 0) {
    return err.stack.split('\n')[0].trim();
  }
  if (err && typeof err.message === 'string') return err.message;
  return String(err);
}

function shortText(text, limit) {
  const value = String(text === undefined ? '' : text);
  return value.length > limit ? value.slice(0, limit) + '…' : value;
}

/** 插件抛错 → result.error：冻结表内的 code 原样透传，其余一律 E_INTERNAL（带栈首行）。 */
function errorOf(err) {
  const code = err && typeof err === 'object' ? err.code : undefined;
  if (typeof code === 'string' && FROZEN_CODES.has(code)) {
    const message = typeof err.message === 'string' && err.message.length > 0 ? err.message : code;
    return { code: code, message: shortText(message, 1000) };
  }
  return { code: 'E_INTERNAL', message: shortText(stackHead(err), 1000) };
}

function cloneJson(value) {
  if (value === undefined) return null;
  return JSON.parse(JSON.stringify(value));
}

// ---------------------------------------------------------------------------
// bridge：全部转成 {"t":"bridge"} 交给宿主，按 rid 等回包
// ---------------------------------------------------------------------------

/**
 * 发给宿主的 `api` 用宿主白名单短名，与 packages/park_runtime/lib/src/bridge.dart 的
 * kBridgeApis 一致：fetch / store.get / store.set / store.remove / log.write /
 * auth.openLogin / auth.status / now。crypto.* 在引擎内算，不发。
 */
function bridgeCall(api, args) {
  let payload;
  try {
    payload = cloneJson(args === undefined ? {} : args);
  } catch (err) {
    return Promise.reject(makeError('E_INTERNAL', 'bridge args not JSON-serializable: ' + api));
  }
  bridgeSeq += 1;
  const rid = 'b' + bridgeSeq;
  return new Promise((resolve, reject) => {
    pending.set(rid, { resolve: resolve, reject: reject });
    send({ t: 'bridge', rid: rid, api: api, args: payload });
  });
}

function onBridgeResult(message) {
  const rid = message.rid === undefined || message.rid === null ? '' : String(message.rid);
  const entry = pending.get(rid);
  if (!entry) return; // 未知 / 重复 rid：忽略
  pending.delete(rid);
  if (message.ok === false) {
    const source = message.error && typeof message.error === 'object' ? message.error : {};
    const code = typeof source.code === 'string' ? source.code : 'E_HOST';
    const text = typeof source.message === 'string' && source.message.length > 0 ? source.message : code;
    entry.reject(makeError(code, text));
    return;
  }
  entry.resolve(message.result === undefined ? null : message.result);
}

// ---------------------------------------------------------------------------
// crypto：引擎内用 node:crypto 实现（algo 传 sha256 / sha1 / md5 / sha384 / sha512）
// ---------------------------------------------------------------------------

function digestHex(algo, text) {
  const name = String(algo === undefined || algo === null ? '' : algo).toLowerCase();
  if (!DIGEST_ALGOS.has(name)) {
    throw makeError('E_INTERNAL', 'unsupported digest algo: ' + name);
  }
  return crypto.createHash(name).update(String(text === undefined ? '' : text), 'utf8').digest('hex');
}

function hmacHex(algo, key, text) {
  const name = String(algo === undefined || algo === null ? '' : algo).toLowerCase();
  if (!DIGEST_ALGOS.has(name)) {
    throw makeError('E_INTERNAL', 'unsupported hmac algo: ' + name);
  }
  return crypto
    .createHmac(name, String(key === undefined ? '' : key))
    .update(String(text === undefined ? '' : text), 'utf8')
    .digest('hex');
}

// ---------------------------------------------------------------------------
// 沙箱
// ---------------------------------------------------------------------------

function formatArg(value) {
  if (typeof value === 'string') return value;
  try {
    return JSON.stringify(value);
  } catch (err) {
    return String(value);
  }
}

/** console.* 全部映射到 bridge.log.write（评论 200 条环形缓冲由宿主实现）。 */
function makeConsoleShim() {
  const sink = (level) =>
    function () {
      const args = Array.prototype.slice.call(arguments);
      bridgeCall('log.write', { level: level, msg: args.map(formatArg).join(' ') }).catch(function () {
        /* 日志失败不影响业务 */
      });
    };
  return {
    log: sink('info'),
    info: sink('info'),
    debug: sink('debug'),
    warn: sink('warn'),
    error: sink('error'),
  };
}

function makeBridge() {
  return {
    fetch: function (options) {
      return bridgeCall('fetch', options);
    },
    store: {
      get: function (key) {
        return bridgeCall('store.get', { key: String(key) });
      },
      set: function (key, value) {
        return bridgeCall('store.set', { key: String(key), value: value === undefined ? null : value });
      },
      remove: function (key) {
        return bridgeCall('store.remove', { key: String(key) });
      },
    },
    crypto: {
      digest: function (algo, text) {
        return digestHex(algo, text);
      },
      hmac: function (algo, key, text) {
        return hmacHex(algo, key, text);
      },
    },
    log: {
      write: function (level, msg) {
        return bridgeCall('log.write', { level: String(level), msg: String(msg) }).then(function () {
          return null;
        });
      },
    },
    auth: {
      openLogin: function (url) {
        return bridgeCall('auth.openLogin', { url: String(url) });
      },
      status: function () {
        return bridgeCall('auth.status', {});
      },
    },
    now: function () {
      // 必须由宿主给时间（不自己 Date.now），保证插件与宿主时钟一致。
      return bridgeCall('now', {});
    },
  };
}

/**
 * 把关掉的全局真正关掉。
 * 注意 JSON 不注入宿主对象，用上下文自带的 JSON 内建，避免跨 realm 对象外泄。
 */
const HARDEN_SCRIPT = [
  'globalThis.eval = undefined;',
  'globalThis.Function = undefined;',
  'globalThis.fetch = undefined;',
  'globalThis.XMLHttpRequest = undefined;',
  'globalThis.require = undefined;',
  'globalThis.process = undefined;',
  'globalThis.importScripts = undefined;',
  'globalThis.WebAssembly = undefined;',
].join('\n');

function createSandbox() {
  const Source = {
    register: function (handlers) {
      handler = handlers && typeof handlers === 'object' ? handlers : {};
    },
  };
  return { Source: Source, bridge: makeBridge(), console: makeConsoleShim() };
}

function loadPlugin(dir) {
  handler = null;
  const absDir = path.resolve(String(dir === undefined || dir === null ? '' : dir));
  const entry = path.join(absDir, 'main.js');
  if (!fs.existsSync(entry)) {
    return { ok: false, error: { code: 'E_NOTFOUND', message: 'main.js not found: ' + entry } };
  }
  const sandbox = createSandbox();
  const context = vm.createContext(sandbox, {
    name: 'park-source',
    codeGeneration: { strings: false, wasm: false },
  });
  try {
    vm.runInContext(HARDEN_SCRIPT, context, { filename: 'engine-harden.js' });
    const code = fs.readFileSync(entry, 'utf8');
    vm.runInContext(code, context, { filename: entry, displayErrors: true });
  } catch (err) {
    handler = null;
    return { ok: false, error: { code: 'E_PARSE', message: shortText(stackHead(err), 500) } };
  }
  if (!handler) {
    return {
      ok: false,
      error: { code: 'E_PARSE', message: 'main.js did not call Source.register' },
    };
  }
  return { ok: true };
}

// ---------------------------------------------------------------------------
// Venera 源装载：adapter → source → register
// ---------------------------------------------------------------------------

const VENERA_ADAPTER = path.join(__dirname, 'venera_adapter.js');

/**
 * 载入一个 Venera ComicSource。
 * @param {string} sourcePath 源 .js 绝对路径（用户从 index.json 安装）
 * @param {Object<string,*>} store 预取的该源 store（Venera 源同步读 loadData，所以先灌进内存）
 */
async function loadVeneraSource(sourcePath, store) {
  handler = null;
  const absAdapter = path.resolve(VENERA_ADAPTER);
  const absSource = path.resolve(String(sourcePath || ''));
  if (!fs.existsSync(absAdapter)) {
    return { ok: false, error: { code: 'E_INTERNAL', message: 'venera_adapter.js missing' } };
  }
  if (!fs.existsSync(absSource)) {
    return { ok: false, error: { code: 'E_NOTFOUND', message: 'source file not found: ' + absSource } };
  }

  const sandbox = createSandbox();
  sandbox.__parkStore = makeSyncStore(store || {});
  const context = vm.createContext(sandbox, {
    name: 'park-venera-source',
    codeGeneration: { strings: false, wasm: false },
  });
  try {
    vm.runInContext(HARDEN_SCRIPT, context, { filename: 'engine-harden.js' });
    vm.runInContext(fs.readFileSync(absAdapter, 'utf8'), context, { filename: 'venera_adapter.js' });
    const code = fs.readFileSync(absSource, 'utf8');
    vm.runInContext(code, context, { filename: absSource, displayErrors: true });
    // 找源类名：`class X extends ComicSource`
    const m = /class\s+([A-Za-z_$][\w$]*)\s+extends\s+ComicSource\b/.exec(code);
    if (!m) throw makeError('E_PARSE', 'source file has no "class X extends ComicSource"');
    // 顶层 class 在 vm 脚本里不是 globalThis 的属性，所以按**名字**在同一上下文求值，
    // 再把类本身传给注册器（不在适配器里查 globalThis）。
    vm.runInContext(
      'globalThis.__venera.registerVeneraSource(typeof ' + m[1] + ' !== "undefined" ? ' + m[1] + ' : null)',
      context,
      { filename: 'venera-register.js' }
    );
  } catch (err) {
    handler = null;
    const code = err && err.code && FROZEN_CODES.has(err.code) ? err.code : 'E_PARSE';
    return { ok: false, error: { code: code, message: shortText(String(err && err.message ? err.message : err), 500) } };
  }
  if (!handler) {
    return { ok: false, error: { code: 'E_PARSE', message: 'venera source did not register' } };
  }
  return { ok: true };
}

/**
 * Venera 源把 loadData 当同步用；Park 的 store 是异步桥。做法：宿主预取整份 store
 * 灌进内存，读同步返回；写改内存并异步落盘（fire-and-forget，失败只记日志）。
 */
function makeSyncStore(initial) {
  const mem = Object.assign(Object.create(null), initial || {});
  const pendingWrites = [];
  return {
    load: function (key) {
      const v = mem[key];
      return v === undefined ? null : v;
    },
    save: function (key, value) {
      mem[key] = value;
      pendingWrites.push(bridgeCall('store.set', { key: String(key), value: value === undefined ? null : value }).catch(function () {}));
      return value;
    },
    remove: function (key) {
      delete mem[key];
      pendingWrites.push(bridgeCall('store.remove', { key: String(key) }).catch(function () {}));
      return true;
    },
    flush: function () {
      return Promise.all(pendingWrites.splice(0)).then(function () {});
    },
  };
}

// ---------------------------------------------------------------------------
// invoke
// ---------------------------------------------------------------------------

function jsonReplacer(key, value) {
  const kind = typeof value;
  if (kind === 'function' || kind === 'symbol' || kind === 'bigint') {
    throw makeError(
      'E_PARSE',
      'result is not JSON-serializable: field "' + String(key) + '" is ' + kind
    );
  }
  return value;
}

/** 返回体必须能 JSON.parse(JSON.stringify(x))：否则 E_PARSE。 */
function serializable(value) {
  if (value === undefined) {
    throw makeError('E_PARSE', 'invoke returned undefined (result must be pure JSON)');
  }
  let text;
  try {
    text = JSON.stringify(value, jsonReplacer);
  } catch (err) {
    if (err && err.code === 'E_PARSE') throw err;
    throw makeError('E_PARSE', 'result is not JSON-serializable: ' + stackHead(err));
  }
  if (typeof text !== 'string') {
    throw makeError('E_PARSE', 'result is not JSON-serializable (top-level ' + typeof value + ')');
  }
  return JSON.parse(text);
}

async function runInvoke(message) {
  const rid = message.rid === undefined || message.rid === null ? null : String(message.rid);
  const method = String(message.method === undefined ? '' : message.method);
  try {
    if (!handler) throw makeError('E_PARSE', 'no plugin loaded (send {"t":"load"} first)');
    if (!METHODS.has(method)) throw makeError('E_UNSUPPORTED', 'unknown method: ' + method);
    const fn = handler[method];
    if (typeof fn !== 'function') throw makeError('E_UNSUPPORTED', 'method not implemented: ' + method);
    const params = cloneJson(message.params === undefined ? {} : message.params);
    const data = await fn(params);
    send({ t: 'result', rid: rid, ok: true, data: serializable(data) });
  } catch (err) {
    send({ t: 'result', rid: rid, ok: false, error: errorOf(err) });
  }
}

// ---------------------------------------------------------------------------
// 串行队列：同一实例同时只跑一个 invoke，其余排队
// ---------------------------------------------------------------------------

const queue = [];
let pumping = false;

function enqueue(task) {
  queue.push(task);
  if (pumping) return;
  pumping = true;
  void (async function pump() {
    while (queue.length > 0) {
      const next = queue.shift();
      try {
        await next();
      } catch (err) {
        process.stderr.write('[engine] task failed: ' + stackHead(err) + '\n');
      }
    }
    pumping = false;
  })();
}

let closed = false;

function shutdown() {
  closed = true;
  for (const entry of pending.values()) {
    entry.reject(makeError('E_INTERNAL', 'engine disposed'));
  }
  pending.clear();
  handler = null;
  try {
    rl.close();
  } catch (err) {
    /* ignore */
  }
  if (process.stdin && typeof process.stdin.destroy === 'function') process.stdin.destroy();
  process.exitCode = 0;
}

// ---------------------------------------------------------------------------
// 行协议
// ---------------------------------------------------------------------------

function dispatch(line) {
  let message;
  try {
    message = JSON.parse(line);
  } catch (err) {
    return; // 坏行忽略
  }
  if (!message || typeof message !== 'object') return;
  switch (message.t) {
    case 'load':
      enqueue(function () {
        const result = loadPlugin(message.dir);
        send({ t: 'loaded', ok: result.ok, error: result.error });
      });
      return;
    // Venera 源（index.json 里的 .js）：源文件是数据，适配器先入沙箱，再载入源，再注册。
    case 'loadVenera':
      enqueue(async function () {
        const result = await loadVeneraSource(message.sourcePath, message.store);
        send({ t: 'loaded', ok: result.ok, error: result.error });
      });
      return;
    case 'invoke':
      enqueue(function () {
        return runInvoke(message);
      });
      return;
    case 'bridgeResult':
      onBridgeResult(message);
      return;
    case 'dispose':
      shutdown();
      return;
    default:
      return; // 未知 t 忽略（契约第 3 节规则 3）
  }
}

const rl = readline.createInterface({ input: process.stdin, terminal: false });
rl.on('line', function (line) {
  if (closed) return;
  const trimmed = line.trim();
  if (trimmed.length === 0) return;
  dispatch(trimmed);
});
rl.on('close', function () {
  if (!closed) {
    closed = true;
    process.exitCode = 0;
  }
});

process.on('uncaughtException', function (err) {
  process.stderr.write('[engine] uncaughtException: ' + stackHead(err) + '\n');
});
process.on('unhandledRejection', function (err) {
  process.stderr.write('[engine] unhandledRejection: ' + stackHead(err) + '\n');
});
