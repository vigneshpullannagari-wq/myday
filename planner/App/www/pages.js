/* Week, Year and Journal, plus helpers the other pages share */
const monday = d => add(d, -((day(d).getDay() + 6) % 7));
const V = { wk: monday(today()), m: null, note: null, q: '', pen: '#ffffff', erase: false };
const btn = (a, t, x = '') => `<button class="btn" data-a="${a}" ${x}>${t}</button>`;
const head = (r, acts = '') => `<div class="phd"><div data-r="${r}"></div><div class="acts" style="margin:0">${acts}</div></div>`;
const H1 = t => `<h1>${t}</h1>`;
const pct = (a, b) => b ? Math.round(a / b * 100) : 0;
const bar = (p, c = 'var(--ac)') => `<span class="bar"><i style="transform:scaleX(${Math.max(0, Math.min(1, p))});background:${c}"></i></span>`;
const ring = (p, s = 64, t = '') => `<span class="ring" style="width:${s}px;height:${s}px"><svg viewBox="0 0 44 44" aria-hidden="true"><circle cx="22" cy="22" r="19" fill="none" stroke="rgba(255,255,255,.17)" stroke-width="4"/><circle cx="22" cy="22" r="19" fill="none" stroke="var(--ac)" stroke-width="4" stroke-linecap="round" pathLength="100" stroke-dasharray="${Math.max(.01, p * 100)} 100" transform="rotate(-90 22 22)"/></svg><b>${t}</b></span>`;
const hrs = m => m >= 60 ? Math.floor(m / 60) + 'h' + (m % 60 ? ' ' + pad(m % 60) : '') : m + 'm';
const empty = t => `<p class="mut empty">${t && t.split(' ').length < 4 ? t : 'Nothing yet'}</p>`;

/* ---------- week ---------- */
Object.assign(R, {
  weekhd: () => { const a = day(V.wk), b = day(add(V.wk, 6)), l = list('task').filter(t => t.d >= V.wk && t.d <= add(V.wk, 6)); return H1(`${a.getDate()} ${MO[a.getMonth()]} to ${b.getDate()} ${MO[b.getMonth()]}`, `${l.filter(t => t.done).length} of ${plural(l.length, 'task')} done, ${hrs(list('focus').filter(f => f.d >= V.wk && f.d <= add(V.wk, 6)).reduce((s, f) => s + f.min, 0))} of focus`); },
  week: () => Array.from({ length: 7 }, (_, i) => { const d = add(V.wk, i), D = day(d), l = on(d), c = cfg(), sch = D.getDay() % 6 !== 0, off = skipS(d), br = offOn(d); return `<section class="col glass ${d === today() ? 'is' : ''}" data-day="${d}"><header><span>${WD[D.getDay()]}</span><strong>${D.getDate()}</strong><button class="btn sm" data-a="new" data-d="${d}" aria-label="Add to ${WDL[D.getDay()]}">+</button></header>${br ? `<p class="sch brk"><span>${h(br.k)}</span><button data-a="brk" aria-label="Edit time off">Edit</button></p>` : sch ? `<p class="sch ${off ? 'off' : ''}"><span>${off ? 'No school' : `School ${h12(c.s1)} to ${h12(c.s2)}`}</span><button data-a="skips" data-v="${d}" aria-label="${off ? 'Put school back on' : 'Remove school on'} ${WDL[D.getDay()]}">${off ? 'Undo' : '×'}</button></p>` : ''}${l.map(t => `<div class="chip ${t.done ? 'done' : ''} ${t.dl ? 'due' : ''}" data-task="${h(t.id)}"><button class="tk ${justId === t.id ? 'just' : ''}" data-a="tick" data-id="${h(t.id)}" aria-pressed="${!!t.done}" aria-label="Done: ${h(t.t)}"></button><button data-a="edit" data-id="${h(t.id)}"><span>${h(t.t)}</span><small>${[t.dl ? 'Due' : '', h12(t.h), t.sub ? t.sub.replace(/ (HL|SL|ab initio)$/, '') : ''].filter(Boolean).join(', ')}</small></button></div>`).join('')}</section>`; }).join('')
});
PAGES.week = () => { setTimeout(() => { const w = $('.week'), t = $('.col.is'); if (w && t) w.scrollLeft = t.offsetLeft - w.offsetLeft - 12; }, 40); return `${head('weekhd', btn('wk', '‹', 'data-v="-7" aria-label="Previous week"') + btn('wk', 'This week', 'data-v="0"') + btn('wk', '›', 'data-v="7" aria-label="Next week"') + btn('brk', 'Time off') + btn('reset', 'Sunday reset'))}<div class="week" data-r="week"></div>`; };
const sunday = () => {
  const a = monday(today()), wk = list('task').filter(t => t.d >= a && t.d <= today()), left = wk.filter(t => !t.done && !t.dl && t.d < today()), next = add(a, 7), hb = list('habit').reduce((s, x) => { for (let d = a; d <= today(); d = add(d, 1)) if (x.days.includes(day(d).getDay())) { s[1]++; if (hDone(x, d)) s[0]++; } return s; }, [0, 0]);
  open('Sunday reset', `<div class="trio"><div><strong>${wk.filter(t => t.done).length}</strong>tasks done</div><div><strong>${hrs(focusMin(a))}</strong>focused</div><div><strong>${pct(hb[0], hb[1])}%</strong>habits kept</div></div>${left.length ? `<h3>Left over</h3>${left.map(t => `<div class="task" style="min-height:50px"><span style="flex:1">${h(t.t)}</span><button class="btn sm" data-a="rsmove" data-id="${h(t.id)}">Next week</button><button class="btn sm" data-a="rsdrop" data-id="${h(t.id)}">Drop</button></div>`).join('')}` : '<p class="mut" style="margin-top:14px">Nothing left over from this week.</p>'}<form data-f="reset"><h3>Top three for the week of ${day(next).getDate()} ${MO[day(next).getMonth()]}</h3>${[0, 1, 2].map(i => `<input class="inp" name="n${i}" maxlength="140" aria-label="Weekly priority ${i + 1}" placeholder="${['Biggest thing this week', 'Second', 'Third'][i]}" style="margin-bottom:8px">`).join('')}<div class="acts"><button class="btn pri">Set up my week</button></div></form>`);
};

/* ---------- year ---------- */
const byDate = () => { const m = {}; for (const t of list('task')) (m[t.d] ||= []).push(t); return m; };
Object.assign(R, {
  yearhd: () => { if (V.m != null) return H1(MOL[V.m] + ' 2027', 'Tap a day to open it'); const l = list('task').filter(t => t.d.startsWith('2027')); return H1('2027', `${plural(l.filter(t => t.dl && !t.done).length, 'deadline')} ahead, ${plural(l.filter(t => t.done).length, 'task')} done`); },
  yearact: () => V.m == null ? '' : btn('ym', '‹', `data-v="${V.m - 1}" aria-label="Previous month" ${V.m ? '' : 'disabled'}`) + btn('ym', 'Whole year', 'data-v=""') + btn('ym', '›', `data-v="${V.m + 1}" aria-label="Next month" ${V.m < 11 ? '' : 'disabled'}`),
  year: () => {
    const M = byDate(), t0 = today();
    if (V.m == null) return `<div class="year">${MOL.map((n, m) => { const off = (new Date(2027, m, 1).getDay() + 6) % 7, len = new Date(2027, m + 1, 0).getDate(), dl = []; let c = '<i></i>'.repeat(off); for (let k = 1; k <= len; k++) { const d = `2027-${pad(m + 1)}-${pad(k)}`, l = M[d] || [], dn = l.filter(x => x.done).length, due = l.some(x => x.dl && !x.done); if (due) dl.push(l.find(x => x.dl && !x.done)); c += `<i class="d ${due ? 'due' : ''} ${d === t0 ? 'is' : ''}" style="${l.length && !due ? `background:color-mix(in oklab,var(--ac) ${dn ? 30 + 60 * dn / l.length : 26}%,transparent)` : ''}"></i>`; } return `<button class="mon glass" data-a="ym" data-v="${m}" aria-label="Open ${n}"><span class="hd"><b>${n}</b></span><span class="mg">${c}</span><small>${dl.length ? h(dl[0].t) + (dl.length > 1 ? ` and ${dl.length - 1} more` : '') : 'No deadlines'}</small></button>`; }).join('')}</div><p class="key"><i class="due"></i>Deadline<i style="background:color-mix(in oklab,var(--ac) 26%,transparent)"></i>Planned<i style="background:var(--ac)"></i>All done</p>`;
    const m = V.m, off = (new Date(2027, m, 1).getDay() + 6) % 7, len = new Date(2027, m + 1, 0).getDate(); let c = '<span></span>'.repeat(off); for (let k = 1; k <= len; k++) { const d = `2027-${pad(m + 1)}-${pad(k)}`, l = (M[d] || []).sort(byTime); c += `<button data-a="yd" data-v="${d}" class="${d === t0 ? 'is' : ''}" aria-label="${k} ${MOL[m]}, ${plural(l.length, 'task')}"><b>${k}</b>${l.slice(0, 3).map(t => `<em class="${t.dl ? 'due' : ''} ${t.done ? 'done' : ''}">${h(t.t)}</em>`).join('')}${l.length > 3 ? `<em class="more">${l.length - 3} more</em>` : ''}</button>`; }
    return `<div class="bigm glass"><div class="wdn">${['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].map(x => `<span>${x}</span>`).join('')}</div><div class="bg">${c}</div></div>`;
  }
});
PAGES.year = () => `<div class="phd"><div data-r="yearhd"></div><div class="acts" style="margin:0" data-r="yearact"></div></div><div data-r="year" id="yr"></div>`;

const shrink = async f => { const b = await createImageBitmap(f), k = Math.min(1, 1600 / Math.max(b.width, b.height)), c = document.createElement('canvas'); c.width = b.width * k; c.height = b.height * k; c.getContext('2d').drawImage(b, 0, 0, c.width, c.height); return new Promise(r => c.toBlob(r, 'image/jpeg', .86)); };

/* exam mode replaces the home screen */
Object.assign(R, {
  exleft: () => { const e = exams()[0]; return e ? `<strong>${gap(today(), e.d) || 'Today'}</strong>${gap(today(), e.d) ? (gap(today(), e.d) === 1 ? 'day' : 'days') + ' to ' : ''}${h(e.sub)}` : 'No exams added'; },
  extop: () => { const l = exams(); return `<div class="hd"><h2>Topics left</h2><button class="btn sm" data-a="exammode">Exit</button></div>${l.length ? l.slice(0, 4).map(e => { const t = e.topics || [], n = t.filter(x => x.ok).length; return `<div class="exs"><div class="hd"><b>${h(e.sub)}${e.t ? ', ' + h(e.t) : ''}</b><span class="mut">${n} of ${t.length}</span></div>${bar(t.length ? n / t.length : 0)}<div class="tops">${t.map((x, i) => `<button data-a="topic" data-id="${e.id}" data-i="${i}" aria-pressed="${!!x.ok}">${h(x.t)}</button>`).join('')}</div></div>`; }).join('') : empty('Add exams and topics on the School page.')}`; }
});
const homePage = PAGES.today;
PAGES.today = () => cfg().exam ? `<div class="top"><div style="flex:1"><div class="line1"><div class="air" data-r="air"></div><p data-r="date"></p></div><h1 class="big">Exam mode</h1></div><div class="left" data-r="exleft"></div></div><div class="sky"></div><div class="stack rise"><div class="exg"><div class="pan glass" data-r="extop"></div><div class="card glass" data-r="list"></div><div class="card glass focus" data-r="focus"></div></div><div class="note1" data-r="foot"></div></div>` : homePage();

/* ---------- actions and forms ---------- */
const swap = f => { const y = $('#yr'); if (!y || calm()) { f(); return; } y.animate([{ opacity: 1, transform: 'none' }, { opacity: 0, transform: `scale(${V.m == null ? 1.06 : .95})` }], { duration: 170, easing: 'ease-in' }).onfinish = () => { f(); setTimeout(() => y.animate([{ opacity: 0, transform: `scale(${V.m == null ? 1.05 : .94})` }, { opacity: 1, transform: 'none' }], { duration: 380, easing: 'cubic-bezier(.2,1,.3,1)' }), 20); }; };
Object.assign(A, {
  wk: b => { V.wk = +b.dataset.v ? add(V.wk, +b.dataset.v) : monday(today()); const w = $('.week'); paint(); if (w && !calm() && +b.dataset.v) setTimeout(() => w.animate([{ opacity: .2, transform: `translateX(${+b.dataset.v * 6}px)` }, { opacity: 1, transform: 'none' }], { duration: 380, easing: 'cubic-bezier(.2,.9,.25,1)' }), 10); }, reset: sunday,
  rsmove: b => { const t = one('task', b.dataset.id); DB.put('task', { ...t, d: add(monday(today()), 7), h: '' }); setTimeout(sunday, 30); }, rsdrop: b => { DB.del('task', b.dataset.id); setTimeout(sunday, 30); },
  ym: b => { const v = b.dataset.v; swap(() => { V.m = v === '' ? null : +v; paint(); }); }, yd: b => { sel = b.dataset.v; go('today'); }
});
Object.assign(FORMS, {
  reset: f => { const m = add(monday(today()), 7); [0, 1, 2].forEach(i => { const v = f['n' + i].trim(); if (v) { if (sampling()) DB.put('set', { ...cfg(), off: 1 }); DB.put('task', { id: uid(), t: v, d: m, h: '', sub: SUBJ.find(s => s[1].test(v))?.[0] || '' }); } }); V.wk = m; close(); go('week'); toast('Your week is set up'); },
});

A.skips = b => { const d = b.dataset.v, l = cfg().skip || [], keep = l.filter(x => x > add(today(), -60)); setCfg({ skip: l.includes(d) ? keep.filter(x => x !== d) : [...keep, d] }); };

const brkT = x => x.a === x.b ? nice(x.a) : `${day(x.a).getDate()} ${MO[day(x.a).getMonth()]} to ${day(x.b).getDate()} ${MO[day(x.b).getMonth()]}`;
A.brk = () => { const l = (cfg().brk || []).filter(x => x.b >= today()).sort((a, b) => a.a < b.a ? -1 : 1); open('Time off', `<form data-f="brk"><div class="seg dps brs">${['Sick day', 'Holiday', 'Day off'].map((k, i) => `<label><input type="radio" name="k" value="${k}" ${i ? '' : 'checked'}><span>${k}</span></label>`).join('')}</div><div class="two">${field('From', `<input name="a" type="date" required value="${today()}">`)}${field('To', `<input name="b" type="date" required value="${today()}">`)}</div><p class="mut">No school and no workouts on these days.</p><div class="acts"><button class="btn pri">Save</button></div></form>${l.length ? `<div class="rows">${l.map(x => `<div class="rw"><span>${h(x.k)}<small>${brkT(x)}</small></span><button class="btn sm" data-a="brkx" data-id="${x.id}">Remove</button></div>`).join('')}</div>` : ''}`); const f = $('[data-f=brk]'); f.a.addEventListener('change', () => { if (f.b.value < f.a.value) f.b.value = f.a.value; }); };
A.brkx = b => { const was = cfg().brk || []; setCfg({ brk: was.filter(x => x.id !== b.dataset.id) }); A.brk(); };
FORMS.brk = f => { const [a, b] = [f.a, f.b].sort(); if (gap(a, b) > 120) return toast('Keep it under 4 months'); const was = cfg().brk || [], x = { id: uid(), a, b, k: f.k }; setCfg({ brk: [...was.filter(y => y.b > add(today(), -400)), x] }); close(); toast(`${f.k}: ${brkT(x)}`, () => setCfg({ brk: was })); };
