// com.demo.multi —— 三媒体 fixture 插件（真 JS，非伪代码）。
// 只与本地 mock-server 通信；网络一律走 bridge.fetch，插件内不碰任何其它 IO。
// 媒体类别由 filter.kind 决定（缺省 comic），feed 用 /v1/feed?kind=。
const KINDS = ['comic', 'novel', 'video'];
const DEFAULT_KIND = 'comic';

// 故障注入字段：filter.fail / filter.delay / filter.badjson / filter.oversize
// 非空就原样拼到请求 URL 上，由 mock-server 制造对应故障（403 / 慢 / 坏 JSON / 超限）。
const INJECT_KEYS = ['fail', 'delay', 'badjson', 'oversize'];

function injectOf(source) {
  const out = {};
  if (!source || typeof source !== 'object') return out;
  for (let i = 0; i < INJECT_KEYS.length; i += 1) {
    const key = INJECT_KEYS[i];
    const value = source[key];
    if (value === undefined || value === null || value === '') continue;
    out[key] = String(value);
  }
  return out;
}

function hasKeys(value) {
  if (!value || typeof value !== 'object') return false;
  for (const key in value) {
    if (value[key] !== undefined) return true;
  }
  return false;
}

function merge(base, extra) {
  const out = {};
  for (const key in base) out[key] = base[key];
  for (const key in extra) out[key] = extra[key];
  return out;
}

function withQuery(path, params) {
  const parts = [];
  for (const key in params) {
    const value = params[key];
    if (value === undefined || value === null) continue;
    parts.push(encodeURIComponent(key) + '=' + encodeURIComponent(String(value)));
  }
  if (parts.length === 0) return path;
  return path + (path.indexOf('?') < 0 ? '?' : '&') + parts.join('&');
}

function kindOf(params) {
  const p = params || {};
  const raw = p.filter && p.filter.kind !== undefined && p.filter.kind !== null ? p.filter.kind : null;
  if (raw === null) return DEFAULT_KIND;
  const value = String(raw);
  for (let i = 0; i < KINDS.length; i += 1) {
    if (KINDS[i] === value) return value;
  }
  return DEFAULT_KIND;
}

function pageNumber(value) {
  const num = Number(value);
  if (!isFinite(num) || num < 1) return 1;
  return Math.floor(num);
}

async function request(path, params) {
  const base = (await bridge.store.get('baseUrl')) || 'http://127.0.0.1:8787';
  const res = await bridge.fetch({
    url: withQuery(base + path, params),
    method: 'GET',
    timeoutMs: 15000,
  });
  if (res.status === 403 || res.status === 429) {
    throw { code: 'E_BLOCKED', message: '源拒绝访问：' + res.status };
  }
  if (res.status === 404) throw { code: 'E_NOTFOUND', message: '作品或章节不存在' };
  if (res.status >= 500) throw { code: 'E_NETWORK', message: '源服务异常：' + res.status };
  if (res.status < 200 || res.status >= 300) {
    throw { code: 'E_HOST', message: '意外的状态码：' + res.status };
  }
  try {
    return JSON.parse(res.text);
  } catch (err) {
    throw { code: 'E_PARSE', message: '返回体不是合法 JSON' };
  }
}

function pageResult(body) {
  const items = [];
  if (body && body.items && typeof body.items.length === 'number') {
    for (let i = 0; i < body.items.length; i += 1) items.push(body.items[i]);
  }
  let next = null;
  if (body && typeof body.next === 'string' && body.next.length > 0) next = body.next;
  return { items: items, next: next };
}

function chapterList(body) {
  const chapters = [];
  if (body && body.chapters && typeof body.chapters.length === 'number') {
    for (let i = 0; i < body.chapters.length; i += 1) chapters.push(body.chapters[i]);
  }
  return chapters;
}

Source.register({
  async feed(params) {
    const p = params || {};
    const body = await request(
      '/v1/feed',
      merge({ kind: kindOf(p), page: pageNumber(p.page) }, injectOf(p.filter))
    );
    return pageResult(body);
  },

  async search(params) {
    const p = params || {};
    const query = typeof p.query === 'string' ? p.query : '';
    const body = await request(
      '/v1/search',
      merge({ kind: kindOf(p), q: query, page: pageNumber(p.page) }, injectOf(p.filter))
    );
    return pageResult(body);
  },

  async detail(params) {
    const p = params || {};
    const inject = injectOf(hasKeys(p.filter) ? p.filter : p);
    const body = await request('/v1/detail', merge({ id: String(p.id || '') }, inject));
    return { work: body ? body.work : null, chapters: chapterList(body) };
  },

  async chapter(params) {
    const p = params || {};
    let source = hasKeys(p.filter) ? p.filter : null;
    if (!source) {
      const stored = await bridge.store.get('inject');
      if (stored && typeof stored === 'object') {
        source = stored;
      } else if (typeof stored === 'string' && stored.length > 0) {
        try {
          source = JSON.parse(stored);
        } catch (err) {
          source = null;
        }
      }
    }
    if (!source && hasKeys(p)) source = p;
    return request('/v1/chapter', merge({ id: String(p.id || '') }, injectOf(source)));
  },
});
