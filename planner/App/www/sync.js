/* One planner on every device: items travel through your private link, and the newest change wins.
   The web planner reaches the link through Claude's connector, the iPad app reaches it directly. */
const SY = {
  s: null, code: '', msg: '', at: 0, busy: 0, hold: 0,
  on: () => NAT ? !!NAT.link : !!cfg().ln,
  st() { return this.s ||= { seq: 0, first: 1, out: {}, ...((NAT ? NAT.sync : store('sync27')) || {}) }; },
  keep() { clearTimeout(this.k); this.k = setTimeout(() => NAT ? NAT.post('sync', JSON.stringify(this.st())) : store('sync27', this.st()), 300); },
  mark(k, id) { if (this.taking) return; this.st().out[k + '/' + id] = 1; this.keep(); this.soon(NAT ? 1200 : 3500); },
  owe(k, id) { this.st().out[k + '/' + id] = 1; this.keep(); this.soon(1500); },
  soon(ms) { if (!this.on() || this.hold) return; clearTimeout(this.t); this.t = setTimeout(() => this.now(), ms); },
  async call(tool, args) {
    if (NAT) { let r; try { r = await fetch(NAT.link + '/api', { method: 'POST', body: JSON.stringify({ tool, args }), signal: AbortSignal.timeout(45000) }); } catch { throw { code: 'net' }; } if (r.status === 404) throw { code: 'gone' }; const j = await r.json().catch(() => ({ error: 'Your link gave an answer the app could not read.' })); if (j.error) throw { code: 'tool_error', message: j.error }; return j; }
    if (!LW.m) throw { code: 'na' }; const r = await LW.m.callTool('WHOOP', tool, args, { cache: false }), p = typeof r.payload === 'string' ? JSON.parse(r.payload) : r.payload; if (p?.v !== 1) throw { code: 'shape' }; return p;
  },
  boot() {
    if (this.on()) this.now(); this.gap = NAT ? 10000 : 30000; setInterval(() => { if (this.on() && !document.hidden && !this.hold && Date.now() - this.at > this.gap) this.now(); }, 3000);
    document.addEventListener('visibilitychange', () => { if (this.on() && !this.hold) this.now(); }); addEventListener('online', () => this.on() && this.now());
  },
  async now(asked) {
    if (this.busy) { this.again = 1; return false; } if (!this.on() && !asked) return false; this.busy = 1; if (asked) this.hold = 0; paint(); const S = this.st(); let ok = false;
    try {
      /* on the very first sync, work out what each side is missing */
      const seen = new Map(); for (let more = 1; more;) { const p = await this.call('planner_pull', { since: S.seq }); if (S.first) for (const [k, it] of p.items) seen.set(k + '/' + it.id, it.u); this.take(p.items); S.seq = p.seq; more = p.more; }
      if (S.first) { for (const k of KINDS) for (const it of Object.values(DB.d[k])) if ((seen.get(k + '/' + it.id) || 0) < it.u) S.out[k + '/' + it.id] = 1; S.first = 0; }
      for (; ;) {
        const batch = []; let size = 0; for (const key of Object.keys(S.out)) { const i = key.indexOf('/'), k = key.slice(0, i), it = DB.d[k]?.[key.slice(i + 1)]; if (!it) { delete S.out[key]; continue; } const n = JSON.stringify(it).length + (k === 'img' && !it.x ? 180000 : 0); if (n > 880000) { if (!this.big) { this.big = 1; toast('One drawing is too big to sync. Split it into two pages.'); } delete S.out[key]; continue; } if (batch.length && (size + n > 300000 || batch.length > 149)) break; batch.push([key, k, it]); size += n; }
        if (!batch.length) break; await this.call('planner_push', { items: await Promise.all(batch.map(async x => [x[1], JSON.parse(JSON.stringify(x[1] === 'img' ? await NX.forLink(x[2]) : x[2]))])) }); for (const [key, k, it] of batch) if (DB.d[k][it.id]?.u === it.u) delete S.out[key];
      }
      this.code = ''; this.at = Date.now(); ok = true;
    } catch (e) { this.code = e?.code || 'other'; this.msg = String(e?.message || '').slice(0, 200); this.at = Date.now(); if (!NAT && !['server_unavailable', 'rate_limited', 'upstream_error', 'na'].includes(this.code)) this.hold = 1; }
    this.busy = 0; this.keep(); paint(); if (this.again) { this.again = 0; this.soon(600); } return ok;
  },
  take(items) {
    let ch = 0; this.taking = 1; for (const [k, it] of items) { if (!KINDS.includes(k) || typeof it?.id !== 'string') continue; if (!DB.got(k, it)) continue; ch++; if (DB.d[k][it.id] === it) delete this.st().out[k + '/' + it.id]; if (!NAT) DB.q.set(k + '/' + it.id, [k, it.id]); if (typeof NX !== 'undefined' && (k === 'note' || k === 'pg')) NX.remote(k, DB.d[k][it.id]); if (k === 'img' && it.j) { const { j, ...o } = it; DB.d.img[it.id] = o; if (!NAT) DB.q.delete('img/' + it.id); NX.fromLink(it); } } this.taking = 0;
    if (ch) { DB.keep(); if (!NAT) DB.flush(); applySet(); paint(); }
  },
  why() { return { net: 'No internet, or your link isn\'t answering. Changes are kept and sent later.', gone: 'That link no longer exists. Connect again from your link\'s page.', tool_error: this.msg || 'Your link reported a problem.', shape: 'That connector isn\'t your private link. Check its address in Claude.' }[this.code] || wWhy(this.code, this.msg); }
};
const syT = () => SY.busy ? 'Syncing' : SY.code ? 'Not synced' : SY.at ? 'Synced ' + ago(SY.at) : 'Waiting to sync';
R.syp = () => { const n = Object.keys(SY.st().out).length, me = NAT ? 'web planner' : 'iPad app'; return SY.on() ? `<div class="syn"><i class="${SY.code ? '' : 'ok'}"></i><span style="flex:1"><b>${SY.code ? 'Not synced right now' : `In step with your ${me}`}</b><small>${SY.code ? h(SY.why()) : syT()}${n ? ` ${plural(n, 'change')} waiting.` : ''}</small></span><button class="btn" data-a="synow">${SY.busy ? 'Syncing' : 'Sync now'}</button></div>` : `<div class="syn"><i></i><span style="flex:1"><b>Not connected to your ${me}</b><small>${NAT ? 'Scan the code on your private link\'s page.' : ''}</small></span>${NAT ? '<button class="btn pri" data-a="natlink">Enter address</button>' : '<button class="btn" data-a="wguide">Guide</button>'}</div>`; };
Object.assign(A, {
  synow: async () => { toast(await SY.now(1) ? 'Everything is up to date' : SY.why() || 'Still syncing'); },
  natlink: () => open('Connect to your web planner', `<p class="mut">The easy way: open your private link's page on your computer and scan its code with this iPad's camera.</p><form data-f="natlink" style="margin-top:16px">${field('Or paste the private address', '<input name="u" required autocapitalize="off" autocorrect="off" spellcheck="false" placeholder="https://planner-link.you.workers.dev/c/...">')}<div class="acts"><button class="btn pri">Connect</button></div></form>`),
  natun: () => { NAT.post('link', ''); NAT.link = ''; SY.s = { seq: 0, first: 1, out: {} }; SY.keep(); SY.code = ''; paint(); toast('This iPad is disconnected. Your planner stays on it.'); }
});
FORMS.natlink = f => { const m = f.u.trim().match(/^(https:\/\/[a-z0-9.-]+)\/[co]\/([a-f0-9]{48})(\/mcp)?\/?$/i); if (!m) return toast('That isn\'t a private link address'); close(); NAT.setLink(m[1] + '/c/' + m[2]); };

/* every reminder due between two moments, shared by the iPad and Mac apps */
const alKinds = () => ({ task: 1, ev: 1, dl: 1, bed: 1, pay: 1, ...(cfg().al || {}) });
const alerts = (from, to) => {
  const at = (d, t) => day(d).getTime() + mins(t) * 60000, T = today(), al = alKinds(), L = [], put = (id, t, b, w) => w > from && w < to && L.push({ id, t, b, at: w });
  for (const t of list('task')) { if (t.done || t.d < T) continue; if (al.task && t.h) put('t' + t.id, t.t, `At ${h12(t.h)}`, at(t.d, t.h) - 10 * 60000); if (al.dl && t.dl) { put('d' + t.id, t.t, 'Due tomorrow', at(add(t.d, -1), '18:00')); put('e' + t.id, t.t, 'Due today', at(t.d, '07:30')); } }
  if (al.dl) for (const e of exams()) put('x' + e.id, `${e.sub} exam tomorrow`, e.t || 'Pack your bag and sleep early', at(add(e.d, -1), '18:00'));
  if (al.ev) for (let i = 0; i < 31; i++) { const d = add(T, i); for (const e of evOn(d)) { if (!(e.rep ? evStart(e, d) : e.d === d)) continue; if (e.h) put('v' + e.id + d, evT(e, d), `At ${h12(e.h)}`, at(d, e.h) - 30 * 60000); else put('v' + e.id + d, evT(e, d), 'Today', at(d, '08:00')); } }
  if (al.pay) for (const r of recs()) { const d = T.slice(0, 8) + pad(Math.min(r.day, mLen(T.slice(0, 7)))); put('r' + r.id, `${r.n} ${r.inc ? 'comes in' : 'goes out'} today`, rs(r.amt), at(d, '09:00')); }
  if (al.bed) { const b = tonight().bed; put('bed', 'Wind down', `In bed by ${h12(b)} for a ${h12(tonight().wake)} wake-up`, at(T, b) - 30 * 60000); for (let i = 1; i < 7; i++) put('bed' + i, 'Wind down', `Bedtime is ${h12(cfg().bed)}`, at(add(T, i), cfg().bed) - 30 * 60000); }
  return L.sort((a, b) => a.at - b.at);
};
const AL = [['task', 'Tasks with a time', '10 minutes before'], ['ev', 'Events and birthdays', '30 minutes before, or 8 am on the day'], ['dl', 'Deadlines and exams', 'The evening before and that morning'], ['bed', 'Bedtime', '30 minutes before'], ['pay', 'Regular payments', 'At 9 am on the day']];
const alRows = () => { const al = alKinds(); return `<div class="wdo">${AL.map(([k, n, d]) => `<div class="sr"><span>${n}</span><button class="sw" role="switch" data-a="natal" data-v="${k}" aria-checked="${!!al[k]}" aria-label="${n}"><i></i></button></div>`).join('')}</div>`; };
A.natal = b => { const k = b.dataset.v, al = alKinds(); al[k] = al[k] ? 0 : 1; setCfg({ al }); b.setAttribute('aria-checked', !!al[k]); };

/* ---------- only inside the iPad app ---------- */
if (NAT) {
  document.documentElement.classList.add('nat');
  NAT.setLink = async u => { NAT.link = u; NAT.post('link', u); SY.s = { seq: 0, first: 1, out: {} }; SY.code = ''; SY.hold = 0; toast('Connecting'); if (await SY.now(1)) { toast('Connected. Your web planner is here.'); if (await LW.sync(1)) paint(); else LW.code = ''; go(page, 0, 1); } else toast(SY.why()); };
  /* what the lock screen and widgets need, worked out here and shown by the iPad */
  NAT.brief = () => {
    const T = today();
    const w = who(), [s, sp] = safe(), ex = exams()[0], pl = planned(T);
    return { alerts: cfg().aon ? alerts(Date.now() + 5000, Date.now() + 30 * 864e5).slice(0, 60) : [], widget: { d: T, rec: wLast('rec')?.[0] ?? null, strain: wLast('st')?.[0] ?? null, sleep: wLast('sl')?.[0] ?? null, bed: h12(tonight().bed), work: sessOn(T) || wGym(T) ? 'Done' : pl ? pl.n : 'Rest day', safe: Math.max(0, Math.round(s - sp)), exam: ex ? { n: ex.sub, d: ex.d } : null, next: list('task').filter(t => !t.done && t.d >= T && t.d <= add(T, 7)).sort((a, b) => a.d < b.d ? -1 : a.d > b.d ? 1 : byTime(a, b)).slice(0, 12).map(t => ({ t: t.t, d: t.d, h: h12(t.h), dl: t.dl ? 1 : 0 })) } };
  };
  let last = ''; setInterval(() => { const b = NAT.brief(), j = JSON.stringify(b); if (j !== last) { last = j; NAT.post('brief', j); } }, 3000);
  SN.splice(5, 0, ['ipad', 'iPad']); SETS.ipad = () => `<div class="c2e">${pan('Web planner', '<div data-r="syp"></div>' + (NAT.link ? '<button class="lk" data-a="natun" style="color:var(--mut)">Disconnect this iPad</button>' : ''))}${pan('Privacy', `<div class="sr"><span>Lock with ${h(NAT.bio || 'passcode')}</span><button class="sw" role="switch" data-a="natlock" aria-checked="${!!NAT.lock}" aria-label="Lock"><i></i></button></div>`)}</div>${pan('Alerts', `<div class="sr"><span>Allow alerts</span><button class="sw" role="switch" data-a="nataon" aria-checked="${!!cfg().aon}" aria-label="Allow alerts"><i></i></button></div>${alRows()}`)}`;
  Object.assign(A, { natlock: b => { NAT.lock = !NAT.lock; NAT.post('lock', NAT.lock ? '1' : ''); b.setAttribute('aria-checked', NAT.lock); }, nataon: b => { const v = cfg().aon ? 0 : 1; setCfg({ aon: v }); b.setAttribute('aria-checked', !!v); if (v) NAT.post('ask', ''); }, pencil: b => NAT.ink(b.dataset.id) });
  /* Apple Pencil pages open in the iPad's own drawing screen, and come back as the same strokes the web uses */
  NAT.ink = async id => { if (NX.off) return; const p = NX.pg(id) || one('pg', id), n = p && one('note', p.n); if (n) NAT.post('ink', JSON.stringify({ id, t: n.t || '', ink: (p.ink || []).map(NX.wide), bg: p.bi ? 'plain' : p.bg || n.bg || 'dots', pc: p.bi ? 'white' : n.pc || 'dark', h: NX.pageH(p), back: await NX.backOf(id) })); };
  NAT.inkDone = (id, ink, t, bg) => { if (NX.off) return; const open = NX.pg(id), p = open || one('pg', id), n = p && one('note', p.n); if (!n) return; const { u, ...o } = p, q = { ...o, ink: ink.map(NX.pack) }; if (open) { NX.put([[id, q]]); NX.redo1(id); NX.save(1); } else DB.put('pg', q); if ((t && t !== n.t) || (bg && !p.bi && bg !== (p.bg || n.bg || 'dots'))) { DB.put('note', { ...one('note', n.id), t: t || n.t, ...(p.bi ? {} : { bg }) }); if (open) NX.show(n.id); } };
  document.addEventListener('keydown', e => { if (!e.metaKey) return; const p = NAV[+e.key - 1]; if (p) { e.preventDefault(); go(p[0]); } else if (e.key === ',') { e.preventDefault(); go('settings'); } else if (e.key === 'n') { e.preventDefault(); A.new({ dataset: {} }); } });
  NAT.bye = () => { clearTimeout(DB.t); NAT.post('save', JSON.stringify(DB.d)); clearTimeout(SY.k); NAT.post('sync', JSON.stringify(SY.st())); if (SY.on() && Object.keys(SY.st().out).length) SY.now(); };
  addEventListener('error', e => NAT.post('log', 'page error ' + e.message)); addEventListener('unhandledrejection', e => NAT.post('log', 'page error ' + (e.reason?.message || e.reason)));
  setTimeout(() => NAT.post('ready', ''), 0);
}
