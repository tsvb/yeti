{
  const $ = id => document.getElementById(id), el = (tag, text, cls) => { const e = document.createElement(tag); if (text != null) e.textContent = text; if (cls) e.className = cls; return e; };
  const clock = s => s == null ? '' : `${Math.floor(s / 60)}:${String(Math.round(s % 60)).padStart(2, '0')}`;
  const plural = (n, w) => `${n.toLocaleString()} ${w}${n === 1 ? '' : 's'}`;
  let shows = [], loose = [], chosen = 0, files = new Map(), own = false, verdicts = {};

  for (const n of STATUS.need) { const d = el('div'); d.append(el('h3', n.title), el('p', n.text)); $('need').append(d); }
  $('stamp').textContent = STATUS.updated;
  for (const s of STATUS.state) { const d = el('div', null, 'bar'); const t = el('div'); t.append(el('b', s.title), el('div', s.word)); d.append(t, el('div', s.text)); $('state').append(d); }

  let worker;
  function start() {
    worker = new Worker('worker.js');
    worker.onerror = () => { $('say').textContent = 'The engine could not start in this browser. Try Chrome, Edge or Safari on a computer.'; };
    worker.onmessage = ({ data }) => {
      if (data.type === 'progress') $('say').textContent = `Reading ${data.done.toLocaleString()} of ${plural(data.total, 'file')}…`;
      if (data.type === 'error') $('say').textContent = `Something went wrong: ${data.text}`;
      if (data.type !== 'done') return;
      shows = data.result.shows; loose = data.result.loose; chosen = 0; verdicts = {};
      const ask = shows.filter(s => !s.sorted).length;
      $('say').textContent = `${own ? '' : 'Made-up samples: '}${plural(shows.length, 'show')} found, ${shows.length - ask} sorted without help, ${ask} asking for a look.` +
        (loose.length ? ` ${plural(loose.length, 'other audio file')} left alone.` : '') + (data.unread ? ` ${plural(data.unread, 'file')} could not be read.` : '');
      draw();
    };
  }
  const sample = () => { own = false; files.clear(); stop(); worker.postMessage({ type: 'sample', files: SAMPLES }); };
  function load(list) {
    own = true; stop(); files = new Map(list.map(f => [f.path, f.file]));
    if (!list.length) { $('say').textContent = 'That folder is empty.'; return; }
    worker.postMessage({ type: 'sort', files: list });
  }

  function draw() {
    $('list').replaceChildren(...shows.map((s, i) => {
      const b = el('button'); b.setAttribute('aria-current', i === chosen);
      b.append(el('span', s.date.value || 'Date unknown', 'date'), el('b', s.band.value || 'Band unknown'));
      const small = el('small', [s.venue.value, s.city].filter(Boolean).join(', ') || 'Venue unknown');
      if (!s.sorted) small.append(' · ', el('span', 'Needs a look', 'mark')); b.append(small);
      b.onclick = () => { chosen = i; draw(); if (innerWidth < 821) $('card').scrollIntoView({ behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' }); };
      return b;
    }));
    const c = $('card'), s = shows[chosen]; c.replaceChildren();
    if (!s) { c.append(el('h3', own ? 'No live shows found in that folder' : 'Choose a folder to begin')); return; }
    c.append(el('div', s.date.value || 'Date unknown', 'date'), el('h3', (s.band.value || 'Band unknown') + (s.showOfDay ? ` (${s.showOfDay} show)` : '')));
    c.append(el('div', [s.venue.value || 'Venue unknown', s.city, s.region, s.country].filter(Boolean).join(', ')));
    for (const q of s.questions) { const d = el('div', null, 'ask'); d.append(el('p', q.text)); if (q.choices.length) d.append(el('p', 'Could be: ' + q.choices.join(' · '), 'muted')); c.append(d); }
    for (const d of s.duplicates) c.append(el('p', `Second copy found in “${d.folder}”: ${d.reason}`, 'muted'));
    if (s.otherSources.length) c.append(el('p', `${plural(s.otherSources.length, 'other recording')} of this night kept.`, 'muted'));
    const ol = el('ol'); let set;
    s.tracks.forEach((t, i) => {
      if (t.set !== set) { set = t.set; if (set) ol.append(el('div', set, 'set')); }
      const li = el('li'), b = el('button'), title = el('span', (t.title || 'Title unknown') + (t.segue ? ' >' : ''));
      if (t.certainty < 1) title.append(el('span', '  not sure', 'mark')); if (t.note) title.append(el('span', '  ' + t.note, 'muted'));
      b.append(el('span', t.n, 'muted'), title, el('span', clock(t.seconds), 'muted')); b.onclick = () => play(s, i); li.dataset.key = s.id + '/' + i; li.append(b); ol.append(li);
    });
    c.append(ol);
    const why = el('details'); why.append(el('summary', 'How it knows'));
    for (const [k, f] of [['Band', s.band], ['Date', s.date], ['Venue', s.venue]]) why.append(el('p', `${k}: ${f.evidence.join('; ') || 'nothing in the folder says'}`));
    why.append(el('p', 'Folder: ' + s.folders.join(', '))); c.append(why);
    if (own) {
      const j = el('div', null, 'judge'); j.append(el('span', 'Is this show completely right?'));
      for (const v of ['Right', 'Wrong']) { const b = el('button', v); b.setAttribute('aria-pressed', verdicts[s.id] === v); b.onclick = () => { verdicts[s.id] = v; draw(); }; j.append(b); }
      const all = Object.keys(verdicts).length; if (all) {
        const count = (v, sorted) => shows.filter(x => verdicts[x.id] === v && x.sorted === sorted).length;
        const text = `${all} of ${shows.length} shows checked: ${count('Right', true)} right without help, ${count('Right', false) + count('Wrong', false)} asked for a look, ${count('Wrong', true)} confidently wrong.`;
        const b = el('button', 'Copy the score (no show names)'); b.onclick = () => navigator.clipboard.writeText(text).then(() => { b.textContent = 'Copied'; }, () => { b.textContent = text; }); j.append(b);
      }
      c.append(j);
    }
    mark();
  }

  // Preview playback: each song is scheduled to start on the exact sample where the last one ends.
  let ctx, run = 0, now = null, nodes = [];
  function stop() { run++; nodes.forEach(n => { try { n.stop(); } catch {} }); nodes = []; now = null; mark(); }
  function mark() { document.querySelectorAll('#card li').forEach(li => li.classList.toggle('on', li.dataset.key === now)); }
  async function play(s, i) {
    const key = s.id + '/' + i; if (now === key) return stop();
    stop(); if (!own) { $('say').textContent = 'The samples have no sound. Choose a folder of your own to play it.'; return; }
    ctx ??= new AudioContext(); ctx.resume(); const mine = run; now = key; mark(); let at = 0;
    for (let k = i; k < s.tracks.length; k++) {
      const t = s.tracks[k], file = files.get(t.file); let buffer;
      try { buffer = await ctx.decodeAudioData(await file.arrayBuffer()); }
      catch { if (mine === run) $('say').textContent = 'This browser cannot play that file type. The app is meant to.'; if (k === i) return stop(); break; }
      if (mine !== run) return;
      const n = ctx.createBufferSource(); n.buffer = buffer; n.connect(ctx.destination);
      const from = t.start || 0, len = t.start != null && t.seconds ? t.seconds : buffer.duration - from;
      if (at < ctx.currentTime) at = ctx.currentTime + .05; n.start(at, from, len); nodes.push(n);
      const startsAt = at, id = s.id + '/' + k; setTimeout(() => { if (mine === run) { now = id; mark(); } }, (startsAt - ctx.currentTime) * 1000);
      at += len; // decode the next one while this plays, but no further ahead
      while (mine === run && ctx.currentTime < startsAt) await new Promise(r => setTimeout(r, 500));
      if (mine !== run) return;
    }
  }

  $('sample').onclick = sample;
  $('folder').onchange = e => load([...e.target.files].map(file => ({ path: file.webkitRelativePath || file.name, file })));
  addEventListener('dragover', e => e.preventDefault());
  addEventListener('drop', async e => {
    e.preventDefault(); const out = [];
    const walk = async (entry, base) => {
      if (entry.isFile) out.push({ path: base + entry.name, file: await new Promise((y, n) => entry.file(y, n)) });
      else { const r = entry.createReader(); for (;;) { const part = await new Promise((y, n) => r.readEntries(y, n)); if (!part.length) break; for (const x of part) await walk(x, base + entry.name + '/'); } }
    };
    for (const x of [...e.dataTransfer.items].map(i => i.webkitGetAsEntry?.()).filter(Boolean)) await walk(x, ''); load(out);
  });
  start(); sample();
}
