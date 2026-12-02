/// 在插件的 main.js 之前跑的脚本：把 `mosaic` 接口（docs/plugins/api.md）放好。
///
/// 这里只是个壳，**权限在 Dart 那边检查**（`PluginInstance`），改它绕不过去。
/// `__mosaic` 是 App 调插件用的入口；`__mosaicSend` 拿走以后就从全局删掉。
String pluginPrelude({required int api}) =>
    _prelude.replaceFirst('__API__', '$api');

const String _prelude = r'''
(function () {
  const raw = globalThis.__mosaicSend;
  delete globalThis.__mosaicSend;
  const { stringify, parse } = JSON;
  const send = (message) => raw(stringify(message));
  const handlers = Object.create(null);
  const commands = Object.create(null);
  const pending = new Map();
  let sequence = 0;
  const api = __API__;
  const asked = async (message) => parse(await ask(message));
  const text = (v) => (v === undefined || v === null ? '' : String(v));
  const audioHandlers = Object.create(null);

  const report = (e) =>
    send({ op: 'error', text: String(e) + (e && e.stack ? '\n' + e.stack : '') });
  const ask = (message) =>
    new Promise((resolve, reject) => {
      const id = ++sequence;
      pending.set(id, { resolve, reject });
      send({ ...message, id });
    });
  const call = (fn, arg) => {
    try {
      const r = fn(arg);
      if (r && typeof r.then === 'function') r.then(undefined, report);
    } catch (e) {
      report(e);
    }
  };
  // 日志里一个参数怎么显示：对象、列表变成 JSON（不然只有 [object Object]），出错带上堆栈
  const show = (v) => {
    if (typeof v === 'string') return v;
    if (v instanceof Error) return String(v) + (v.stack ? '\n' + v.stack : '');
    if (typeof v === 'object' && v !== null) {
      try { return stringify(v); } catch (e) { return String(v); }
    }
    return String(v);
  };
  // 和别的调用一样同步送过去：日志的先后和真正发生的先后一致
  const logAt = (level) => (...args) => {
    send({ op: 'log', level, text: args.map(show).join(' ') });
  };
  const needFunction = (fn, where) => {
    if (typeof fn !== 'function') throw new TypeError(where + ' 的第二个参数要是函数');
  };

  const mosaic = {
    setState(patch) { send({ op: 'setState', patch }); },
    on(name, fn) { needFunction(fn, 'mosaic.on'); handlers[name] = fn; },
    onCommand(id, fn) { needFunction(fn, 'mosaic.onCommand'); commands[id] = fn; },
    toast(text) { send({ op: 'toast', text: String(text) }); },
    log: logAt('info'),
    storage: Object.freeze({
      get(key) {
        const r = send({ op: 'storageGet', key: String(key) });
        return r === null ? undefined : parse(r);
      },
      set(key, value) {
        send({ op: 'storageSet', key: String(key), value: stringify(value === undefined ? null : value) });
      },
    }),
    fetch(url) {
      return ask({ op: 'fetch', url: String(url) });
    },
  };
  const timers = new Map();
  if (api >= 2) {
    mosaic.copy = (text) => send({ op: 'copy', text: String(text) }) === 'ok';

    const maxDelay = 24 * 60 * 60 * 1000;
    const start = (fn, ms, repeat, args) => {
      if (typeof fn !== 'function') throw new TypeError('定时器的第一个参数要是函数');
      const id = ++sequence;
      const delay = Math.min(Math.max(Math.round(Number(ms)) || 0, 0), maxDelay);
      timers.set(id, { fn, args, repeat });
      if (send({ op: 'timerStart', id, delay, repeat }) === 'ok') return id;
      timers.delete(id);
      return 0;
    };
    const clear = (id) => {
      if (timers.delete(id)) send({ op: 'timerStop', id });
    };
    const define = (name, value) =>
      Object.defineProperty(globalThis, name, { value, writable: true, configurable: true });
    define('setTimeout', (fn, ms, ...args) => start(fn, ms, false, args));
    define('setInterval', (fn, ms, ...args) => start(fn, ms, true, args));
    define('clearTimeout', clear);
    define('clearInterval', clear);
  }
  if (api >= 3) {
    mosaic.pickFile = async (options) => {
      const f = await asked({ op: 'pickFile', types: (options && options.types) || [] });
      return f && Object.freeze({
        name: f.name,
        size: f.size,
        text: () => asked({ op: 'readFile', file: f.file }),
      });
    };
    mosaic.images = Object.freeze({
      pick: () => asked({ op: 'pickImage' }),
      list: () => asked({ op: 'listImages' }),
      remove: (image) => asked({ op: 'removeImage', image: String(image) }),
    });
  }
  if (api >= 4) {
    const notify = async (options) => {
      const o = options || {};
      const message = { op: 'notify', key: text(o.id), title: text(o.title), body: text(o.body) };
      if (o.at !== undefined && o.at !== null) {
        const at = Number(o.at);
        if (!Number.isFinite(at)) {
          throw new TypeError('mosaic.notify 的 at 要是时间：毫秒数（比如 Date.now() + 60000）或者 Date');
        }
        message.at = at;
      }
      return parse(await ask(message));
    };
    notify.cancel = async (id) => {
      await ask({ op: 'notifyCancel', key: text(id) });
    };
    mosaic.notify = Object.freeze(notify);
  }
  if (api >= 5) {
    const number = (v, fallback) => {
      const n = Number(v);
      return Number.isFinite(n) ? n : fallback;
    };
    mosaic.audio = Object.freeze({
      play(options) {
        const o = options || {};
        return asked({
          op: 'audioPlay',
          url: o.url === undefined || o.url === null ? undefined : String(o.url),
          sound: o.sound === undefined || o.sound === null ? undefined : String(o.sound),
          title: text(o.title),
          artist: text(o.artist),
          cover: o.cover === undefined || o.cover === null ? undefined : String(o.cover),
          loop: o.loop === true,
          from: number(o.from, 0),
        });
      },
      pause: () => asked({ op: 'audioPause' }),
      resume: () => asked({ op: 'audioResume' }),
      stop: () => asked({ op: 'audioStop' }),
      seek: (ms) => asked({ op: 'audioSeek', ms: number(ms, 0) }),
      setVolume: (value) => asked({ op: 'audioVolume', value: number(value, 1) }),
      state() {
        const r = send({ op: 'audioState' });
        return r === null ? undefined : parse(r);
      },
      on(name, fn) { needFunction(fn, 'mosaic.audio.on'); audioHandlers[name] = fn; },
      pick: () => asked({ op: 'audioPick' }),
      sounds: () => asked({ op: 'audioSounds' }),
      remove: (id) => asked({ op: 'audioRemove', sound: String(id) }),
    });
  }
  const entry = {
    timer(id) {
      const t = timers.get(id);
      if (!t) return;
      if (!t.repeat) timers.delete(id);
      call(() => t.fn(...t.args));
    },
    event(name, json) {
      const fn = handlers[name];
      if (fn) call(fn, parse(json)); else send({ op: 'unhandled', kind: 'event', name });
    },
    command(id) {
      const fn = commands[id];
      if (fn) call(fn); else send({ op: 'unhandled', kind: 'command', name: id });
    },
    audio(name, json) {
      const fn = audioHandlers[name];
      if (fn) call(fn, parse(json));
    },
    settle(id, ok, value) {
      const p = pending.get(id);
      pending.delete(id);
      if (p) { if (ok) p.resolve(value); else p.reject(new Error(value)); }
    },
  };
  // 换掉引擎自带的 console：它的输出晚一步才到，会排到后面的日志后面去
  globalThis.console = Object.freeze({
    log: logAt('info'),
    info: logAt('info'),
    debug: logAt('info'),
    warn: logAt('warn'),
    error: logAt('error'),
  });
  Object.defineProperty(globalThis, 'mosaic', { value: Object.freeze(mosaic) });
  Object.defineProperty(globalThis, '__mosaic', { value: Object.freeze(entry) });
})();
''';
