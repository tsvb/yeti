// Runs the app's own sorting engine (engine.wasm) off the main thread. Files never leave the browser.
let ex, open = null, slice = null, sliceAt = 0;
const enc = new TextEncoder(), dec = new TextDecoder(), reader = new FileReaderSync();
const mem = () => new Uint8Array(ex.memory.buffer), view = () => new DataView(ex.memory.buffer);
const BLOCK = 1 << 18;

const wasi = new Proxy({
  random_get(p, n) { crypto.getRandomValues(mem().subarray(p, p + n)); return 0; },
  environ_sizes_get(a, b) { view().setUint32(a, 0, true); view().setUint32(b, 0, true); return 0; },
  args_sizes_get(a, b) { view().setUint32(a, 0, true); view().setUint32(b, 0, true); return 0; },
  environ_get: () => 0, args_get: () => 0,
  fd_write(fd, iov, n, out) {
    let total = 0, s = '';
    for (let i = 0; i < n; i++) { const p = view().getUint32(iov + i * 8, true), l = view().getUint32(iov + i * 8 + 4, true); s += dec.decode(mem().slice(p, p + l)); total += l; }
    if (s.trim()) console.log(s); view().setUint32(out, total, true); return 0;
  },
  proc_exit(c) { throw new Error('engine stopped (' + c + ')'); },
}, { get: (t, k) => t[k] ?? (() => 8) });

const host = {
  read(offset, length, into) {
    if (!open) return 0;
    if (length > BLOCK) { const b = new Uint8Array(reader.readAsArrayBuffer(open.slice(offset, offset + length))); mem().set(b, into); return b.length; }
    if (!slice || offset < sliceAt || offset + length > sliceAt + slice.length) {
      sliceAt = offset; slice = new Uint8Array(reader.readAsArrayBuffer(open.slice(offset, offset + BLOCK)));
    }
    const b = slice.subarray(offset - sliceAt, offset - sliceAt + length); mem().set(b, into); return b.length;
  },
};

const ready = (async () => {
  const bytes = await (await fetch('engine.wasm')).arrayBuffer();
  const { instance } = await WebAssembly.instantiate(bytes, { wasi_snapshot_preview1: wasi, host });
  ex = instance.exports; ex._initialize();
})();

function put(bytes) { const p = ex.ss_alloc(bytes.length); mem().set(bytes, p); return p; }
function withText(s, f) { const b = enc.encode(s), p = put(b); try { return f(p, b.length); } finally { ex.ss_free(p); } }
function finish(started, unread) {
  const n = ex.ss_sort(), p = ex.ss_alloc(n || 1); ex.ss_copy_output(p);
  const result = JSON.parse(dec.decode(mem().slice(p, p + n))); ex.ss_free(p);
  postMessage({ type: 'done', result, unread, ms: Math.round(performance.now() - started) });
}

const AUDIO = /\.(flac|mp3|m4a|m4b|mp4|aac|wave?|aif[fc]?|shn|og[ga]|opus|wv|ape|dsf|dff)$/i;
const TEXT = /\.(txt|nfo|md5|ffp|st5|cue|m3u8?|log|rtf|html?|md|text|info|sfv)$/i;

onmessage = async ({ data }) => {
  try {
    await ready;
    const started = performance.now(); let unread = 0; ex.ss_reset();
    if (data.type === 'sample') {
      for (const f of data.files) withText(f.path, (p, n) => {
        if (f.text != null) withText(f.text, (b, l) => ex.ss_file(p, n, l, b, l));
        else if (f.album) withText(f.album, (a, l) => ex.ss_sample(p, n, f.seconds, f.hash || 0, a, l));
        else ex.ss_sample(p, n, f.seconds, f.hash || 0, 0, 0);
      });
      return finish(started, 0);
    }
    const files = data.files.filter(f => !/(^|\/)\./.test(f.path));
    files.forEach(({ path, file }, i) => {
      withText(path, (p, n) => {
        if (AUDIO.test(path)) { open = file; slice = null; if (!ex.ss_audio(p, n, file.size)) unread++; open = null; }
        else if (TEXT.test(path) && file.size < 1e6) {
          const b = new Uint8Array(reader.readAsArrayBuffer(file)), q = put(b); ex.ss_file(p, n, file.size, q, b.length); ex.ss_free(q);
        } else ex.ss_file(p, n, file.size, 0, 0);
      });
      if (i % 20 === 0) postMessage({ type: 'progress', done: i, total: files.length });
    });
    postMessage({ type: 'progress', done: files.length, total: files.length });
    finish(started, unread);
  } catch (e) { postMessage({ type: 'error', text: String(e.message || e) }); }
};
