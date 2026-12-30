// My planner link: a small private server for one person.
// It keeps the web, iPad and iPhone planners in sync, and reads WHOOP for them.
// It needs one D1 database bound as DB. Everything else is set up on its own home page.
import { renderSVG } from "uqr";

const SCOPES = "offline read:recovery read:cycles read:sleep read:workout read:profile read:body_measurement";
const TOOLS = [
  { name: "whoop_sync", title: "Read WHOOP", description: "Reads the owner's WHOOP recovery, strain, sleep and workouts for the last few days. Days are local calendar days. Times in minutes, energy in kcal.",
    inputSchema: { type: "object", properties: { days: { type: "integer", minimum: 1, maximum: 90, description: "How many days back to read. Default 7." } }, additionalProperties: false },
    annotations: { title: "Read WHOOP", readOnlyHint: true, destructiveHint: false, openWorldHint: false } },
  { name: "planner_pull", title: "Get planner changes", description: "Returns items of the owner's 2027 planner (tasks, habits, money, notes and so on) that changed after a point. Start with since 0, and pass the returned seq next time.",
    inputSchema: { type: "object", properties: { since: { type: "integer", minimum: 0 } }, additionalProperties: false },
    annotations: { title: "Get planner changes", readOnlyHint: true, destructiveHint: false, openWorldHint: false } },
  { name: "planner_push", title: "Save planner changes", description: "Saves items of the owner's 2027 planner. The newest version of an item wins, and replaced versions are kept for 30 days.",
    inputSchema: { type: "object", properties: { items: { type: "array", maxItems: 200, items: { type: "array", description: "[kind, item]. An item has an id, a time u in milliseconds, and x: 1 when deleted." } } }, required: ["items"], additionalProperties: false },
    annotations: { title: "Save planner changes", readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false } }
];
const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "content-type", "Access-Control-Allow-Methods": "POST", "Access-Control-Max-Age": "86400" };

export default {
  async fetch(req, env) {
    const url = new URL(req.url), path = url.pathname, GET = req.method === "GET";
    try {
      if (!env.DB) return page("Almost there", "<p>This Worker has no database yet. In Cloudflare, open its Bindings, add a D1 database and name the binding <b>DB</b>. Then reload this page.</p>");
      if (path === "/" && GET) return home(req, url, env);
      if (path === "/login" && GET) return login(url, env);
      if (path === "/callback" && GET) return callback(req, url, env);
      if (req.method === "POST" && ["/claim", "/keys"].includes(path)) { if (req.headers.get("Origin") !== url.origin) return new Response("Not allowed", { status: 403 }); return path === "/claim" ? claim(url, env) : keys(req, url, env); }
      const m = path.match(/^\/(c|o)\/([a-f0-9]{48})(\/mcp|\/api)?$/);
      if (m && same(m[2], await get(env, "key"))) {
        if (m[1] === "o" && !m[3] && GET) return open(url, env, m[2]);
        if (m[1] === "c" && m[3] === "/mcp") return mcp(req, env);
        if (m[1] === "c" && m[3] === "/api") return direct(req, env);
      }
      return new Response("Not found", { status: 404 });
    } catch (e) {
      return page("Something went wrong", `<p>${esc(e.message === "reconnect" ? "WHOOP signed this link out." : e.message)}</p><p><a class="b" href="/">Back</a></p>`, 500);
    }
  }
};

/* ---------- storage ---------- */
let ready;
const table = env => (ready ||= env.DB.batch(["CREATE TABLE IF NOT EXISTS kv (k TEXT PRIMARY KEY, v TEXT)", "CREATE TABLE IF NOT EXISTS items (k TEXT, id TEXT, u INTEGER, j TEXT, s INTEGER, PRIMARY KEY (k, id))", "CREATE UNIQUE INDEX IF NOT EXISTS items_s ON items (s)", "CREATE TABLE IF NOT EXISTS old (k TEXT, id TEXT, u INTEGER, j TEXT, at INTEGER)"].map(q => env.DB.prepare(q))).catch(e => { ready = null; throw e; }));
async function get(env, k) { await table(env); return (await env.DB.prepare("SELECT v FROM kv WHERE k = ?").bind(k).first())?.v ?? null; }
async function put(env, o) { await table(env); await env.DB.batch(Object.entries(o).map(([k, v]) => env.DB.prepare("INSERT INTO kv (k, v) VALUES (?, ?) ON CONFLICT (k) DO UPDATE SET v = excluded.v").bind(k, String(v)))); }

/* ---------- planner sync: newest change wins, and every change gets the next number ---------- */
async function pull(env, since) {
  await table(env); since = Math.max(0, Math.floor(+since || 0));
  const { results } = await env.DB.prepare("SELECT k, j, s FROM items WHERE s > ? ORDER BY s LIMIT 301").bind(since).all();
  const items = []; let size = 0, seq = since, more = results.length > 300;
  for (const r of results.slice(0, 300)) { if (items.length && size + r.j.length > 180000) { more = true; break; } items.push([r.k, JSON.parse(r.j)]); size += r.j.length; seq = r.s; }
  return { v: 1, seq, more, items };
}
async function push(env, items) {
  await table(env); if (!Array.isArray(items) || items.length > 200) throw new Error("Send up to 200 items at a time."); const now = Date.now(), q = [], bad = [];
  for (const x of items) {
    const [k, it] = Array.isArray(x) ? x : [], j = it && typeof it === "object" ? JSON.stringify(it) : "";
    if (!/^[a-z]{2,12}$/.test(k || "") || typeof it?.id !== "string" || !it.id || it.id.length > 100 || !Number.isFinite(it.u) || it.u > now + 864e5 || j.length > 1500000) { bad.push(it?.id ?? null); continue; }
    const u = Math.floor(it.u);
    q.push(env.DB.prepare("INSERT INTO old (k, id, u, j, at) SELECT k, id, u, j, ? FROM items WHERE k = ? AND id = ? AND u < ? AND k NOT IN ('whoop', 'wlog')").bind(now, k, it.id, before(u, j.length)));
    q.push(env.DB.prepare("INSERT INTO items (k, id, u, j, s) VALUES (?, ?, ?, ?, (SELECT COALESCE(MAX(s), 0) + 1 FROM items)) ON CONFLICT (k, id) DO UPDATE SET u = excluded.u, j = excluded.j, s = excluded.s WHERE excluded.u > items.u").bind(k, it.id, u, j));
  }
  if (q.length) { q.push(env.DB.prepare("DELETE FROM old WHERE at < ?").bind(now - 30 * 864e5)); await env.DB.batch(q); }
  return { v: 1, saved: items.length - bad.length, bad };
}
// quick edits in a row keep only the version from before them, and big drawings keep fewer
const before = (u, size) => u - (size > 20000 ? 6e5 : 0);
const run = (env, name, a = {}) => name === "whoop_sync" ? sync(env, a.days) : name === "planner_pull" ? pull(env, a.since) : push(env, a.items);
const say = e => e.message === "reconnect" ? "WHOOP signed this link out. Open the link's home page and connect WHOOP again." : e.message === "nowhoop" ? "WHOOP isn't connected to this link yet. Open the link's home page to connect it." : e.message;
async function direct(req, env) {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: CORS });
  if (req.method !== "POST") return new Response(null, { status: 405, headers: CORS });
  const b = await req.json().catch(() => null), head = { ...CORS, "Cache-Control": "no-store" };
  if (!TOOLS.some(t => t.name === b?.tool)) return Response.json({ error: "Not supported" }, { status: 400, headers: head });
  try { return Response.json(await run(env, b.tool, b.args), { headers: head }); } catch (e) { return Response.json({ error: say(e) }, { status: 502, headers: head }); }
}

/* ---------- set-up pages ---------- */
const base = env => env.WHOOP_API || "https://api.prod.whoop.com";
const rand = n => [...crypto.getRandomValues(new Uint8Array(n))].map(b => b.toString(16).padStart(2, "0")).join("");
const same = (a, b) => { if (!a || !b || a.length !== b.length) return false; let d = 0; for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i); return d === 0; };
const cookie = (req, n) => (req.headers.get("Cookie") || "").match(new RegExp("(?:^|;\\s*)" + n + "=([a-f0-9]+)"))?.[1];
const own = t => `own=${t}; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=31536000`;
const go = (to, set) => new Response(null, { status: 303, headers: { Location: to, "Cache-Control": "no-store", ...(set ? { "Set-Cookie": set } : {}) } });
async function creds(env) { return { id: (env.WHOOP_ID || (await get(env, "wid")) || "").trim(), secret: (env.WHOOP_SECRET || (await get(env, "wsec")) || "").trim() }; }
const COPY = `onclick="navigator.clipboard.writeText(this.previousElementSibling.textContent);this.textContent='Copied'"`;

async function home(req, url, env) {
  const key = await get(env, "key");
  if (!key) return page("Your planner link", '<p>This private link joins your planner on the web and your iPad, and brings in WHOOP. Set it up once, and only you can open it.</p><form method="post" action="/claim"><button class="b">Make it mine</button></form>');
  if (!same(cookie(req, "own"), await get(env, "own"))) return page("This link is taken", `<p>Open it in the browser you set it up with.</p>${(await get(env, "owner")) ? '<p>Or prove it\'s you:</p><p><a class="b" href="/login">Sign in with WHOOP</a></p>' : ""}`, 403);
  const c = await creds(env), on = (await get(env, "refresh")) && !(await get(env, "dead")), n = (await env.DB.prepare("SELECT COUNT(*) n FROM items").first()).n;
  return page("Your planner link", `<p>Anyone who has the private address below can read and change your planner, so don't share it.</p>
<h2>Web planner</h2><ol><li>In Claude, open Customize, then Connectors, and choose Add custom connector.</li><li>Name it exactly <b>WHOOP</b> and paste this address. No sign-in is needed.</li></ol><code>${url.origin}/c/${key}/mcp</code><button class="b s" ${COPY}>Copy</button>
<h2>iPad app</h2><p>Point the iPad's camera at this code, then tap the link.</p><div class="q">${renderSVG(url.origin + "/o/" + key, { border: 2 })}</div>
<h2>WHOOP</h2>${on ? '<p class="ok">Connected</p>' : !c.id || !c.secret ? `<ol><li>Open your app at <a href="https://developer-dashboard.whoop.com" target="_blank" rel="noopener">developer-dashboard.whoop.com</a> and add this Redirect URL:</li></ol><code>${url.origin}/callback</code><button class="b s" ${COPY}>Copy</button><form method="post" action="/keys"><label>Client ID<input name="id" required autocomplete="off" maxlength="200"></label><label>Client Secret<input name="secret" type="password" required autocomplete="off" maxlength="300"></label><button class="b">Save and connect</button></form>` : `<p>Check that your WHOOP app has this Redirect URL: <b>${url.origin}/callback</b></p><p><a class="b" href="/login">Connect WHOOP</a></p>${env.WHOOP_ID ? "" : '<form method="post" action="/keys"><input type="hidden" name="clear" value="1"><button class="t">Change the WHOOP keys</button></form>'}`}
<p class="m">${n} planner item${n === 1 ? "" : "s"} stored here.</p>`);
}
async function claim(url, env) {
  await table(env); const key = rand(24), t = rand(24), r = await env.DB.prepare("INSERT OR IGNORE INTO kv (k, v) VALUES ('key', ?)").bind(key).run();
  if (!r.meta.changes) return go("/"); await put(env, { own: t }); return go("/", own(t));
}
async function keys(req, url, env) {
  if (!same(cookie(req, "own"), await get(env, "own"))) return page("This link is taken", "", 403);
  const f = await req.formData(); if (f.get("clear")) { await put(env, { wid: "", wsec: "" }); return go("/"); }
  await put(env, { wid: String(f.get("id") || "").trim().slice(0, 200), wsec: String(f.get("secret") || "").trim().slice(0, 300) }); return go("/login");
}
async function open(url, env, key) {
  const app = "planner27://link?u=" + encodeURIComponent(`${url.origin}/c/${key}`), r = page("Connect this iPad", `<p>Tap the button to connect the Planner app on this iPad.</p><p><a class="b" href="${app}">Open the Planner app</a></p><p class="m">Install the app first if nothing happens.</p>`);
  r.headers.append("Set-Cookie", own(await get(env, "own"))); return r;
}

/* ---------- WHOOP sign-in ---------- */
async function login(url, env) {
  const c = await creds(env); if (!c.id || !c.secret) return go("/"); const state = rand(8), to = new URL(base(env) + "/oauth/oauth2/auth");
  to.search = new URLSearchParams({ response_type: "code", client_id: c.id, redirect_uri: url.origin + "/callback", scope: SCOPES, state });
  return new Response(null, { status: 302, headers: { Location: to.href, "Set-Cookie": `s=${state}; Path=/callback; HttpOnly; Secure; SameSite=Lax; Max-Age=900`, "Cache-Control": "no-store" } });
}
async function callback(req, url, env) {
  const q = url.searchParams;
  if (q.get("error")) return page("WHOOP said no", `<p>${esc(q.get("error_description") || q.get("error"))}</p><p><a class="b" href="/login">Try again</a></p>`, 400);
  if (!same(cookie(req, "s"), q.get("state"))) return page("That sign-in expired", '<p><a class="b" href="/login">Try again</a></p>', 400);
  const t = await token(env, { grant_type: "authorization_code", code: q.get("code") || "", redirect_uri: url.origin + "/callback" });
  const me = await (await fetch(base(env) + "/developer/v2/user/profile/basic", { headers: { Authorization: "Bearer " + t.access_token } })).json(), id = String(me.user_id || ""), owner = await get(env, "owner"), mine = same(cookie(req, "own"), await get(env, "own"));
  if (!id) throw new Error("WHOOP did not say whose account this is. Try again.");
  if (!mine && owner !== id) return page("This link belongs to someone else", "<p>Only its owner can open it.</p>", 403);
  if (!t.refresh_token) throw new Error("WHOOP did not allow lasting access. Try again.");
  await put(env, { owner: id, access: t.access_token, refresh: t.refresh_token, expiry: Date.now() + (t.expires_in || 3600) * 1000, dead: "" });
  return go("/", own(await get(env, "own")));
}
async function token(env, p) {
  const c = await creds(env);
  const r = await fetch(base(env) + "/oauth/oauth2/token", { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: new URLSearchParams({ ...p, client_id: c.id, client_secret: c.secret }) });
  if (!r.ok) { const e = new Error(r.status === 400 || r.status === 401 ? "WHOOP refused the sign-in. Check the Client ID, the Client Secret and the Redirect URL." : "WHOOP is not answering right now (" + r.status + ")."); e.status = r.status; throw e; }
  return r.json();
}
// WHOOP gives a new refresh token each time and cancels the old one, so only one refresh may run at once
async function access(env, bad) {
  if (!(await get(env, "refresh"))) throw new Error("nowhoop");
  for (let i = 0; i < 20; i++) {
    const a = await get(env, "access");
    if (a && a !== bad && Date.now() < +(await get(env, "expiry")) - 60000) return a;
    if (await get(env, "dead")) throw new Error("reconnect");
    await env.DB.prepare("INSERT OR IGNORE INTO kv (k, v) VALUES ('lock', '0')").run();
    const now = Date.now(), won = await env.DB.prepare("UPDATE kv SET v = ? WHERE k = 'lock' AND CAST(v AS INTEGER) < ?").bind(String(now + 20000), now).run();
    if (won.meta.changes) {
      try {
        const b = await get(env, "access"); if (b !== a) return b;
        const t = await token(env, { grant_type: "refresh_token", refresh_token: await get(env, "refresh"), scope: "offline" });
        await put(env, { access: t.access_token, refresh: t.refresh_token || (await get(env, "refresh")), expiry: Date.now() + (t.expires_in || 3600) * 1000 });
        return t.access_token;
      } catch (e) {
        if (e.status === 400 || e.status === 401) { await put(env, { dead: "1" }); throw new Error("reconnect"); }
        throw e;
      } finally { await put(env, { lock: 0 }); }
    }
    await new Promise(r => setTimeout(r, 400));
  }
  throw new Error("WHOOP is busy. Try again in a minute.");
}

/* ---------- reading ---------- */
async function api(env, path) {
  let bad;
  for (let i = 0; i < 2; i++) {
    const a = await access(env, bad), r = await fetch(base(env) + "/developer" + path, { headers: { Authorization: "Bearer " + a } });
    if (r.status === 401 && !i) { bad = a; continue; }
    if (r.status === 429) throw new Error("WHOOP is limiting requests. Try again in a minute.");
    if (!r.ok) throw new Error("WHOOP error " + r.status);
    return r.json();
  }
}
async function all(env, path, start) {
  const out = []; let next = "";
  for (let i = 0; i < 6; i++) { const j = await api(env, `${path}?limit=25&start=${encodeURIComponent(start)}${next ? "&nextToken=" + encodeURIComponent(next) : ""}`); out.push(...(j.records || [])); next = j.next_token; if (!next) break; }
  return out;
}
const local = (t, off) => { const m = /^([+-])(\d\d):?(\d\d)$/.exec(off || ""); return new Date(Date.parse(t) + (m ? (m[1] === "-" ? -1 : 1) * (+m[2] * 60 + +m[3]) * 60000 : 0)).toISOString(); };
const r1 = (x, n = 0) => x == null ? undefined : Math.round(x * 10 ** n) / 10 ** n, mn = x => x == null ? undefined : Math.round(x / 60000);
async function sync(env, days) {
  days = Math.max(1, Math.min(90, Math.floor(+days || 7))); const start = new Date(Date.now() - (days + 1) * 864e5).toISOString(); await access(env);
  const [rec, cyc, slp, wo] = await Promise.all(["/v2/recovery", "/v2/cycle", "/v2/activity/sleep", "/v2/activity/workout"].map(p => all(env, p, start)));
  const D = {}, at = d => (D[d] ||= { d }), cd = {}, sl = new Map(slp.map(s => [s.id, s])), rc = new Map(rec.map(r => [r.cycle_id, r]));
  for (const c of cyc) { const s = sl.get(rc.get(c.id)?.sleep_id); cd[c.id] = s ? local(s.end, s.timezone_offset).slice(0, 10) : local(new Date(Date.parse(c.start) + 6 * 36e5).toISOString(), c.timezone_offset).slice(0, 10); }
  for (const s of slp) {
    if (s.nap) { const o = at(local(s.start, s.timezone_offset).slice(0, 10)); o.nap = (o.nap || 0) + mn(Date.parse(s.end) - Date.parse(s.start)); continue; }
    const o = at(local(s.end, s.timezone_offset).slice(0, 10)), z = s.score?.stage_summary, n = s.score?.sleep_needed;
    const t = z ? z.total_light_sleep_time_milli + z.total_slow_wave_sleep_time_milli + z.total_rem_sleep_time_milli : null; if (o.sl && mn(t) < o.sl) continue;
    Object.assign(o, { on: local(s.start, s.timezone_offset).slice(0, 16), off: local(s.end, s.timezone_offset).slice(0, 16) });
    if (z) Object.assign(o, { sl: mn(t), light: mn(z.total_light_sleep_time_milli), deep: mn(z.total_slow_wave_sleep_time_milli), rem: mn(z.total_rem_sleep_time_milli), awake: mn(z.total_awake_time_milli), inb: mn(z.total_in_bed_time_milli), cyc: r1(z.sleep_cycle_count), dist: r1(z.disturbance_count) });
    if (n) Object.assign(o, { need: mn((n.baseline_milli || 0) + (n.need_from_sleep_debt_milli || 0) + (n.need_from_recent_strain_milli || 0) + (n.need_from_recent_nap_milli || 0)), debt: mn(n.need_from_sleep_debt_milli), base: mn(n.baseline_milli), nst: mn(n.need_from_recent_strain_milli), nnap: mn(n.need_from_recent_nap_milli) });
    Object.assign(o, { perf: r1(s.score?.sleep_performance_percentage), eff: r1(s.score?.sleep_efficiency_percentage), cons: r1(s.score?.sleep_consistency_percentage), resp: r1(s.score?.respiratory_rate, 1) });
  }
  for (const r of rec) { const d = cd[r.cycle_id], s = r.score; if (d && s) Object.assign(at(d), { rec: r1(s.recovery_score), rhr: r1(s.resting_heart_rate), hrv: r1(s.hrv_rmssd_milli), spo2: r1(s.spo2_percentage, 1), skin: r1(s.skin_temp_celsius, 1) }); }
  for (const c of cyc) { const s = c.score; if (s) Object.assign(at(cd[c.id]), { st: r1(s.strain, 1), kcal: r1(s.kilojoule / 4.184), avg: r1(s.average_heart_rate), max: r1(s.max_heart_rate) }); }
  const workouts = wo.map(w => { const s = w.score || {}, z = s.zone_durations || {}, a = local(w.start, w.timezone_offset); return { id: String(w.id), d: a.slice(0, 10), at: a.slice(11, 16), n: (w.sport_name || "Workout").replace(/[-_]/g, " ").replace(/^\w/, c => c.toUpperCase()), min: mn(Date.parse(w.end) - Date.parse(w.start)), st: r1(s.strain, 1), avg: r1(s.average_heart_rate), max: r1(s.max_heart_rate), kcal: s.kilojoule == null ? undefined : r1(s.kilojoule / 4.184), z: ["one", "two", "three", "four", "five"].map(k => mn(z[`zone_${k}_milli`]) || 0) }; });
  return { v: 1, at: new Date().toISOString(), days: Object.values(D).sort((a, b) => a.d < b.d ? -1 : 1), workouts };
}

/* ---------- connector (MCP) ---------- */
async function mcp(req, env) {
  if (req.method !== "POST") return new Response(null, { status: 405, headers: { Allow: "POST" } });
  let b; try { b = await req.json(); } catch { return Response.json({ jsonrpc: "2.0", id: null, error: { code: -32700, message: "Parse error" } }, { status: 400 }); }
  const list = Array.isArray(b) ? b : [b], out = (await Promise.all(list.map(m => answer(m, env)))).filter(Boolean);
  if (!out.length) return new Response(null, { status: 202 });
  return Response.json(Array.isArray(b) ? out : out[0], { headers: { "Cache-Control": "no-store" } });
}
async function answer(m, env) {
  if (m?.id === undefined || m.id === null) return null;
  const ok = result => ({ jsonrpc: "2.0", id: m.id, result });
  if (m.method === "initialize") return ok({ protocolVersion: ["2025-06-18", "2025-03-26", "2024-11-05"].includes(m.params?.protocolVersion) ? m.params.protocolVersion : "2025-06-18", capabilities: { tools: {} }, serverInfo: { name: "planner-link", title: "WHOOP", version: "2.0.0" } });
  if (m.method === "ping") return ok({});
  if (m.method === "tools/list") return ok({ tools: TOOLS });
  if (m.method === "tools/call" && TOOLS.some(t => t.name === m.params?.name)) {
    try { return ok({ content: [{ type: "text", text: JSON.stringify(await run(env, m.params.name, m.params.arguments)) }] }); }
    catch (e) { return ok({ isError: true, content: [{ type: "text", text: say(e) }] }); }
  }
  return { jsonrpc: "2.0", id: m.id, error: { code: m.method === "tools/call" ? -32602 : -32601, message: "Not supported" } };
}

/* ---------- pages ---------- */
const esc = s => String(s ?? "").replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
function page(title, body, status = 200) {
  return new Response(`<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex"><title>${title}</title><style>body{margin:0;min-height:100vh;display:grid;place-items:center;background:#0a0c14;color:#eef1f8;font:17px/1.55 system-ui,sans-serif}main{max-width:560px;width:100%;box-sizing:border-box;padding:40px 24px}h1{font-size:36px;line-height:1.1;letter-spacing:-.03em;font-weight:600;margin:0 0 12px}h2{font-size:21px;font-weight:600;margin:36px 0 8px;padding-top:26px;border-top:1px solid #262b3b}code{display:block;padding:14px 16px;border-radius:12px;background:#1a1e2c;overflow-wrap:anywhere;font-size:15px}.b{display:inline-block;margin-top:10px;padding:13px 22px;border:0;border-radius:14px;background:#ffb067;color:#2a1404;font:600 17px system-ui;text-decoration:none;cursor:pointer}.s{padding:9px 16px;font-size:15px}.t{background:none;border:0;color:#aeb3c2;font:16px system-ui;text-decoration:underline;cursor:pointer;padding:8px 0}.q{width:230px;padding:10px;border-radius:18px;background:#fff}.q svg{display:block;width:100%}.ok{color:#7fe0a4;font-weight:600}.m{color:#aeb3c2;font-size:15px;margin-top:32px}label{display:block;margin-top:14px;color:#c9cedb;font-size:15px}input{display:block;width:100%;box-sizing:border-box;margin-top:5px;padding:12px 14px;border-radius:12px;border:1px solid #394057;background:#141826;color:#fff;font:16px system-ui}ol{padding-left:22px}li{margin:8px 0}a{color:#ffb067}</style><main><h1>${title}</h1>${body}</main></html>`, { status, headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store", "Referrer-Policy": "same-origin", "X-Frame-Options": "DENY" } });
}
