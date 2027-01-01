/* The sidebar slides in from the left edge, and stays put when "Always show" is on in Settings */
{
  const H = document.documentElement, rail = $('#rail'), grab = $('#rgrab'); let t, sx = null, sy = 0, lx = 999;
  const hid = () => !cfg().bar && innerWidth >= 700, up = () => H.classList.contains('rp');
  const show = () => { clearTimeout(t); t = 0; if (hid() && !$('#dlg').open) H.classList.add('rp'); }, hide = (ms = 0) => { clearTimeout(t); t = setTimeout(() => { t = 0; H.classList.remove('rp'); }, ms); };
  addEventListener('pointermove', e => {
    if (e.pointerType !== 'mouse' || !hid()) return; lx = e.clientX;
    if (!up()) { if (e.clientX <= 12 && !e.buttons) show(); return; }
    if (e.clientX <= rail.getBoundingClientRect().right + 20) { clearTimeout(t); t = 0; } else if (!t) hide(180);
  }, { passive: true });
  /* a quick flick can leave the window without ever touching the edge */
  H.addEventListener('mouseleave', e => { if (!hid()) return; if (e.clientX <= 4 && lx < 200) { show(); hide(900); } else if (up()) hide(180); });
  /* touch: tap the handle or swipe in from the edge, then tap anywhere else to close */
  grab.addEventListener('click', e => { if (up()) return hide(); show(); if (!e.detail) setTimeout(() => $('#rail button')?.focus(), 60); });
  addEventListener('touchstart', e => { const p = e.touches[0]; sx = null; if (!hid()) return; if (up() ? rail.contains(e.target) : p.clientX < 28) { sx = p.clientX; sy = p.clientY; } else if (up() && e.target !== grab) hide(); }, { passive: true });
  addEventListener('touchmove', e => { if (sx == null) return; const p = e.touches[0], dx = p.clientX - sx; if (Math.abs(p.clientY - sy) > 40) return sx = null; if (!up() && dx > 24) { show(); sx = null; } else if (up() && dx < -24) { hide(); sx = null; } }, { passive: true });
  rail.addEventListener('click', e => { if (up() && e.target.closest('button') && matchMedia('(hover:none)').matches) hide(160); });
  rail.addEventListener('focusout', e => { if (up() && e.relatedTarget && !rail.contains(e.relatedTarget)) hide(); });
  addEventListener('keydown', e => { if (e.key === 'Escape' && up()) hide(); });
  A.barsw = b => { const v = cfg().bar ? 0 : 1; setCfg({ bar: v }); H.classList.remove('rp'); b.setAttribute('aria-checked', !!v); };
}
