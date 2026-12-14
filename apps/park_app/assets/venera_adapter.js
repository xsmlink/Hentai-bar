// Venera ComicSource → Park 协议适配器。
//
// 目的：让 Venera 生态的源脚本（如 index.json 里的 49 个漫画源）**一个字不改**就能在
// Park 里跑。做法不是在 Park 里实现整个 Venera 宿主，而是只提供源脚本真正用到的
// 5 个宿主原语，再把它暴露成 `Source.register({feed,search,detail,chapter})`。
//
// 源用到的宿主原语（从真实源统计）→ Park 对应：
//   Network.get/post/put/delete(url, data, headers) → bridge.fetch({url, method, headers, body})
//   this.loadSetting/saveSetting(key, v)               → bridge.store（前缀 setting:）
//   this.loadData/saveData/deleteData(key[, v])        → bridge.store（前缀 data:）
//   Convert.encodeUtf8 / encodeBase64                  → 桥的 convert 能力（本文件内置纯 JS）
//   new Comic / ComicDetails / 返回 {images,next}       → 转成 Work / DetailResult / ComicPayload
//
// 加载方式（宿主 → 引擎）：把本文件内容注入沙箱，再 eval 源文件（源是**数据**，
// 由用户从 index.json 选择安装，壳只负责提供受限环境）。

(function () {
  'use strict';

  // ---------------- 源会看到的宿主对象 ----------------

  const SETTING_PREFIX = 'setting:';
  const DATA_PREFIX = 'data:';

  class Network {
    static async request(method, url, data, headers) {
      const body = typeof data === 'string' ? data : (data == null ? undefined : JSON.stringify(data));
      const res = await bridge.fetch({ url, method, headers: headers || {}, body });
      // Venera 的 Network 返回 {status, body, headers}；Park 的 bridge.fetch 返回 {status, text, headers}
      return { status: res.status, body: res.text, headers: res.headers };
    }
    static get(url, headers) { return Network.request('GET', url, undefined, headers); }
    static post(url, data, headers) { return Network.request('POST', url, data, headers); }
    static put(url, data, headers) { return Network.request('PUT', url, data, headers); }
    static delete(url, data, headers) { return Network.request('DELETE', url, data, headers); }
    static send(method, url, data, headers) { return Network.request(String(method).toUpperCase(), url, data, headers); }
  }

  const Convert = {
    encodeUtf8(s) { return new TextEncoder().encode(String(s)); },
    encodeBase64(bytes) {
      const bin = Array.from(new Uint8Array(bytes), b => String.fromCharCode(b)).join('');
      return btoa(bin);
    },
    encodeUtf: (s) => String(s),
    encodeBase: (s) => String(s),
  };

  // Venera 的数据类：源自己 new 这些；这里只做纯数据容器，适配器最后统一转协议形状。
  class Comic {
    constructor(o) { Object.assign(this, o || {}); }
  }
  class ComicDetails { constructor(o) { Object.assign(this, o || {}); } }
  class ComicSource {
    constructor() {}
    // 持久化：落到 Park 的每源 store（5.3 隔离）
    loadSetting(key) { return __park.load(SETTING_PREFIX + key); }
    saveSetting(key, value) { return __park.save(SETTING_PREFIX + key, value); }
    loadData(key) { return __park.load(DATA_PREFIX + key); }
    saveData(key, value) { return __park.save(DATA_PREFIX + key, value); }
    deleteData(key) { return __park.remove(DATA_PREFIX + key); }
  }

  // ---------------- 宿主注入的持久化钩子（由引擎在 load 时提供） ----------------
  // __park.load/save/remove 是同步签名（Venera 源按同步用），但 bridge.store 是异步的，
  // 所以引擎在 load 前把整个 store 预取进内存，写操作异步落盘、同步返回。
  const __park = globalThis.__parkStore || {
    load: () => null, save: () => {}, remove: () => {},
  };

  // ---------------- 把源实例适配成 Park 协议 ----------------

  function toTags(tags) {
    const out = [];
    const push = (v) => { if (typeof v === 'string' && v && out.length < 20 && !out.includes(v)) out.push(v); };
    if (Array.isArray(tags)) tags.forEach(push);
    else if (tags && typeof tags === 'object') Object.keys(tags).forEach(k => (Array.isArray(tags[k]) ? tags[k] : [tags[k]]).forEach(push));
    return out;
  }

  function toWork(c) {
    const tags = toTags(c.tags);
    return {
      id: String(c.id),
      title: String(c.title || c.id || '未命名').slice(0, 200),
      cover: c.cover || null,
      author: (c.author && String(c.author).slice(0, 200)) || null,
      tags,
      summary: c.description ? String(c.description).slice(0, 2000) : null,
      latest: c.subTitle ? String(c.subTitle).slice(0, 200) : null,
      mediaKind: 'comic',
      extra: c.stars != null ? { stars: c.stars } : null,
    };
  }

  async function loadExplore(source, page) {
    const pages = Array.isArray(source.explore) ? source.explore : [];
    if (pages.length === 0) throw { code: 'E_UNSUPPORTED', message: '该源没有 explore' };
    // 多页 explore 用 store 里记的「当前 explore 下标」，默认第一个
    const idx = Number(source.loadData('__explore_index') || 0) || 0;
    const entry = pages[Math.min(idx, pages.length - 1)];
    const r = await entry.load(page);
    const comics = (r && Array.isArray(r.comics)) ? r.comics : [];
    const maxPage = (r && typeof r.maxPage === 'number') ? r.maxPage : null;
    return {
      items: comics.map(toWork),
      next: (maxPage != null && page >= maxPage) || comics.length === 0 ? null : String(page + 1),
    };
  }

  async function loadSearch(source, query, page) {
    if (!source.search || typeof source.search.load !== 'function') {
      throw { code: 'E_UNSUPPORTED', message: '该源不支持搜索' };
    }
    const r = await source.search.load(query, {}, page);
    const comics = (r && Array.isArray(r.comics)) ? r.comics : [];
    const maxPage = (r && typeof r.maxPage === 'number') ? r.maxPage : null;
    return {
      items: comics.map(toWork),
      next: (maxPage != null && page >= maxPage) || comics.length === 0 ? null : String(page + 1),
    };
  }

  async function loadDetail(source, id) {
    if (!source.comic || typeof source.comic.loadInfo !== 'function') {
      throw { code: 'E_UNSUPPORTED', message: '该源不支持详情' };
    }
    const r = await source.comic.loadInfo(id);
    // 两种返回都要认：Venera 新式 {comic:{…}, eps:[…]}；老式/扁平 {title,…, chapters}
    const details = (r && r.comic && typeof r.comic === 'object') ? r.comic : (r || {});
    const rawEps = r ? (r.eps || r.chapters || details.chapters || details.eps) : null;

    // chapters 可能是数组、对象（id→标题）或 Map（id→标题）——统一成 [{id,title,group}]
    const eps = [];
    if (Array.isArray(rawEps)) {
      for (const e of rawEps) if (e) eps.push({ id: e.id != null ? e.id : e, title: e.title || e.name, group: e.group });
    } else if (rawEps && typeof rawEps.forEach === 'function' && typeof rawEps.has === 'function') {
      for (const [k, v] of rawEps.entries()) eps.push({ id: k, title: typeof v === 'string' ? v : (v && (v.title || v.name)), group: v && v.group });
    } else if (rawEps && typeof rawEps === 'object') {
      for (const k of Object.keys(rawEps)) {
        const v = rawEps[k];
        eps.push({ id: k, title: typeof v === 'string' ? v : (v && (v.title || v.name)), group: v && v.group });
      }
    }
    if (eps.length === 0) eps.push({ id: id, title: '正文', group: null });

    const work = toWork({ ...details, id });
    if (details.title) work.title = String(details.title).slice(0, 200);
    const chapters = eps.map((e, i) => ({
      // 章节 id 用 "<comicId>/<epId>"：chapter() 再拆开调 loadEp(comicId, epId)
      id: String(id) + '/' + String(e.id),
      title: String(e.title || `第 ${i + 1} 章`).slice(0, 200),
      index: i + 1,
      group: e.group || null,
      count: null,
    }));
    return { work, chapters };
  }

  async function loadChapter(source, id) {
    if (!source.comic || typeof source.comic.loadEp !== 'function') {
      throw { code: 'E_UNSUPPORTED', message: '该源不支持章节' };
    }
    // 章节 id 形如 "<comicId>/<epId>"（Venera 的 idMatch 约定）；没有 epId 时用 comicId
    const slash = id.indexOf('/');
    const comicId = slash > 0 ? id.slice(0, slash) : id;
    const epId = slash > 0 ? id.slice(slash + 1) : id;
    const r = await source.comic.loadEp(comicId, epId);
    const images = (r && Array.isArray(r.images)) ? r.images : [];
    const headersFor = (url) => {
      try {
        if (source.comic.onImageLoad) return source.comic.onImageLoad(url, comicId, epId).headers || null;
      } catch (_) {}
      return null;
    };
    return {
      kind: 'comic',
      pages: images.map(url => ({ url: String(url), headers: headersFor(url) })),
    };
  }

  // ---------------- 注册已载入的源类 ----------------
  // 源文件由引擎用 vm.runInContext 载入（和 main.js 同一条路，不放开 codeGeneration），
  // 这里只负责：按类名找到源类 → new → init → 暴露成 Park 协议。
  function registerVeneraSource(Klass) {
    if (typeof Klass !== 'function') throw { code: 'E_PARSE', message: '源文件里找不到继承 ComicSource 的类' };
    const instance = new Klass();
    if (typeof instance.init === 'function') {
      // init 失败不该让源装不上；Venera 自己也是吞错继续
      Promise.resolve().then(() => instance.init()).catch(() => {});
    }
    Source.register({
      feed: async ({ page }) => loadExplore(instance, page || 1),
      search: async ({ query, page }) => loadSearch(instance, query || '', page || 1),
      detail: async ({ id }) => loadDetail(instance, id),
      chapter: async ({ id }) => loadChapter(instance, id),
    });
    return instance;
  }

  // 源文件在本适配器**之后**载入，所以宿主对象必须挂到 globalThis 才可见
  // （IIFE 内的 class 对外部脚本不可见）。
  globalThis.ComicSource = ComicSource;
  globalThis.Network = Network;
  globalThis.Convert = Convert;
  globalThis.Comic = Comic;
  globalThis.ComicDetails = ComicDetails;
  globalThis.__venera = { registerVeneraSource: registerVeneraSource };
})();
