// Venera 源适配探针：真实源脚本（fixtures/venera/lanraragi.js）不改一字 → 适配器 → 引擎 → Park 协议。
// 自带 Lanraragi 形状的 mock（虚构数据），不依赖任何外部进程，不连任何真实站点。
//
//   node harness/probe_venera.mjs         # 全绿 exit 0
import { spawn } from 'node:child_process';
import { createInterface } from 'node:readline';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const REPO = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const BASE = 'http://127.0.0.1:8799';

// 1) 起 mock，等它真的能接请求
const mock = spawn('node', [path.join(REPO, 'fixtures/venera/mock_lanraragi.mjs')], { stdio: ['ignore', 'pipe', 'ignore'] });
mock.stdout.on('data', () => {});
for (let i = 0; i < 30; i++) {
  try { const r = await fetch(BASE + '/api/categories'); if (r.ok) break; } catch (_) {}
  await new Promise((r) => setTimeout(r, 150));
}

// 2) 起引擎
const child = spawn('node', [path.join(REPO, 'harness/engine.js')], { stdio: ['pipe', 'pipe', 'pipe'] });
const waiters = new Map();
const store = new Map();
const send = (m) => child.stdin.write(JSON.stringify(m) + '\n');
createInterface({ input: child.stdout }).on('line', (line) => {
  let m; try { m = JSON.parse(line); } catch { process.stderr.write('[raw] ' + line + '\n'); return; }
  if (m.t === 'bridge') { void onBridge(m); return; }
  const w = waiters.get(String(m.rid)) || waiters.get(m.t);
  if (w) { waiters.delete(String(m.rid) || m.t); w(m); }
});
child.stderr.on('data', (d) => process.stderr.write('[engine] ' + d));

async function onBridge(m) {
  try {
    const a = m.args || {};
    let r = null;
    if (m.api === 'fetch') {
      const u = new URL(a.url);
      const res = await fetch(new URL(BASE + u.pathname + u.search), { method: a.method || 'GET', headers: a.headers, body: a.body });
      r = { status: res.status, headers: Object.fromEntries(res.headers), text: await res.text() };
    } else if (m.api === 'store.get') { r = store.has(a.key) ? store.get(a.key) : null; }
    else if (m.api === 'store.set') { store.set(a.key, a.value); r = true; }
    else if (m.api === 'store.remove') { store.delete(a.key); r = true; }
    else if (m.api === 'log.write') { r = null; }
    else if (m.api === 'now') { r = Date.now(); }
    else { throw Object.assign(new Error('unsupported ' + m.api), { code: 'E_UNSUPPORTED' }); }
    send({ t: 'bridgeResult', rid: m.rid, ok: true, result: r });
  } catch (e) {
    send({ t: 'bridgeResult', rid: m.rid, ok: false, error: { code: e.code || 'E_INTERNAL', message: String(e.message || e) } });
  }
}
const wait = (k, ms = 60000) => new Promise((r) => { const t = setTimeout(() => { waiters.delete(k); r(null); }, ms); waiters.set(k, (m) => { clearTimeout(t); r(m); }); });
const inv = async (rid, method, params) => { const w = wait(rid); send({ t: 'invoke', rid, method, params, timeoutMs: 30000 }); return w; };

// 3) 断言
let failures = 0;
const check = (ok, msg) => { if (!ok) { failures++; console.log('  ✗ ' + msg); } else console.log('  ✓ ' + msg); };

const loaded = wait('loaded');
send({ t: 'loadVenera', sourcePath: path.join(REPO, 'fixtures/venera/lanraragi.js'), store: {} });
const loadResult = await loaded;
check(loadResult && loadResult.ok === true, '真实 Venera 源（Lanraragi）不改一字即加载成功');
if (!(loadResult && loadResult.ok)) console.log('  load error:', JSON.stringify(loadResult));

const feed = await inv('1', 'feed', { page: 1 });
const items = feed && feed.ok ? feed.data.items : [];
check(items.length > 0, 'feed 返回 Work[]（源 explore → 协议）');
check(items.every((w) => w.id && w.title && w.mediaKind === 'comic' && Array.isArray(w.tags)), '每条都是合法 Work：id/title/mediaKind/tags');
check(items.length > 0 && items[0].extra && items[0].extra.stars != null, '源的 stars 保留在 extra（壳原样透传）');

const search = await inv('2', 'search', { query: '', page: 1 });
check(search && search.ok && Array.isArray(search.data.items), 'search 返回 Work[]');

const detail = await inv('3', 'detail', { id: items[0].id });
check(detail && detail.ok && detail.data.work && Array.isArray(detail.data.chapters) && detail.data.chapters.length > 0, 'detail 返回 {work, chapters}（源的 Map chapters 被展开）');
const chapterId = detail && detail.ok ? detail.data.chapters[0].id : null;
const chapter = await inv('4', 'chapter', { id: chapterId });
check(chapter && chapter.ok && chapter.data.kind === 'comic' && Array.isArray(chapter.data.pages) && chapter.data.pages.every((p) => p.url), 'chapter 返回 comic 载荷（pages[].url，headers 透传）');
check([...store.keys()].includes('data:explore_start'), '源的同步 saveData 落到了 Park 的每源 store（分页游标持久化）');

child.kill(); mock.kill();
console.log(failures === 0 ? '[venera] PASS' : '[venera] FAIL ' + failures);
setTimeout(() => process.exit(failures === 0 ? 0 : 1), 200);
