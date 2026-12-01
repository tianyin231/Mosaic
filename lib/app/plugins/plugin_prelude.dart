/// 在插件的 main.js 之前跑的脚本：把 `mosaic` 接口（docs/plugins/api.md）放好。
///
/// 这里只是个壳，**权限在 Dart 那边检查**（`PluginInstance`），改它绕不过去。
/// `__mosaic` 是 App 调插件用的入口；`__mosaicSend` 拿走以后就从全局删掉。
const String pluginPrelude = r'''
(function () {
  const raw = globalThis.__mosaicSend;
  delete globalThis.__mosaicSend;
  const { stringify, parse } = JSON;
  const send = (message) => raw(stringify(message));
  const handlers = Object.create(null);
  const commands = Object.create(null);
  const pending = new Map();
  let sequence = 0;

  const report = (e) =>
    send({ op: 'error', text: String(e) + (e && e.stack ? '\n' + e.stack : '') });
  const call = (fn, arg) => {
    try {
      const r = fn(arg);
      if (r && typeof r.then === 'function') r.then(undefined, report);
    } catch (e) {
      report(e);
    }
  };
  const needFunction = (fn, where) => {
    if (typeof fn !== 'function') throw new TypeError(where + ' 的第二个参数要是函数');
  };

  const mosaic = {
    setState(patch) { send({ op: 'setState', patch }); },
    on(name, fn) { needFunction(fn, 'mosaic.on'); handlers[name] = fn; },
    onCommand(id, fn) { needFunction(fn, 'mosaic.onCommand'); commands[id] = fn; },
    toast(text) { send({ op: 'toast', text: String(text) }); },
    log(...args) { send({ op: 'log', text: args.map(String).join(' ') }); },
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
      return new Promise((resolve, reject) => {
        const id = ++sequence;
        pending.set(id, { resolve, reject });
        send({ op: 'fetch', id, url: String(url) });
      });
    },
  };
  const entry = {
    event(name, json) {
      const fn = handlers[name];
      if (fn) call(fn, parse(json)); else send({ op: 'unhandled', kind: 'event', name });
    },
    command(id) {
      const fn = commands[id];
      if (fn) call(fn); else send({ op: 'unhandled', kind: 'command', name: id });
    },
    settle(id, ok, value) {
      const p = pending.get(id);
      pending.delete(id);
      if (p) { if (ok) p.resolve(value); else p.reject(new Error(value)); }
    },
  };
  Object.defineProperty(globalThis, 'mosaic', { value: Object.freeze(mosaic) });
  Object.defineProperty(globalThis, '__mosaic', { value: Object.freeze(entry) });
})();
''';
