#!/bin/bash
# Runs the app on a simulated iPad against the real link code and checks that both sides get each other's items.
set +e; cd "$(dirname "$0")"; OUT="$1"; APP="$2"; mkdir -p "$OUT"
t() { perl -e 'alarm shift; exec @ARGV' "$@"; }
npm init -y >/dev/null 2>&1; npm i miniflare@4 >/dev/null 2>&1
KEYFILE=/tmp/hubkey node hub.mjs > "$OUT/hub.log" 2>&1 &
for i in $(seq 40); do [ -s /tmp/hubkey ] && break; sleep 1; done
HUB=http://localhost:8788/c/$(cat /tmp/hubkey); cat "$OUT/hub.log"
api() { curl -s -X POST "$HUB/api" -d "$1"; }
NOW=$(($(date +%s)*1000)); TODAY=$(date +%F)
api "{\"tool\":\"planner_push\",\"args\":{\"items\":[[\"set\",{\"id\":\"main\",\"name\":\"Vignesh\",\"off\":1,\"theme\":\"bridge\",\"rain\":0,\"u\":$NOW}],[\"task\",{\"id\":\"web1\",\"t\":\"Sent from the web\",\"d\":\"$TODAY\",\"h\":\"23:30\",\"u\":$NOW}],[\"task\",{\"id\":\"web2\",\"t\":\"Econ IA draft\",\"d\":\"$TODAY\",\"h\":\"\",\"sub\":\"Economics HL\",\"u\":$NOW}]]}}"; echo
UDID=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices']; l=[(rt,x) for rt,v in d.items() if 'iOS' in rt for x in v if x['name'].startswith('iPad')]
p=[x for x in l if '11-inch' in x[1]['name']] or l
print(p[-1][1]['udid'])"); echo "iPad $UDID"
echo boot $(date +%T); t 400 xcrun simctl bootstatus "$UDID" -b >/dev/null; t 300 xcrun simctl install "$UDID" "$APP"
echo installed $(date +%T); sleep 45; xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 >/dev/null 2>&1
b() { base64 | tr -d '\n'; }
LINK=$(printf %s "$HUB" | b)
start() { t 40 xcrun simctl terminate "$UDID" com.vignesh.planner >/dev/null 2>&1; sleep 1; t 120 xcrun simctl launch --stdout="$OUT/app-$1.log" "$UDID" com.vignesh.planner "${@:2}"; echo "launched $1 $(date +%T)"; }
shot() { t 60 xcrun simctl io "$UDID" screenshot "$OUT/$1.png" >/dev/null 2>&1; echo "shot $1 $(date +%T)"; }
# waits for a line in the app's log, up to $3 seconds
until_log() { for i in $(seq $(($3 / 2))); do grep -q "$2" "$OUT/app-$1.log" 2>/dev/null && return 0; sleep 2; done; echo "no '$2' in $1"; return 1; }
J1=$(b <<'JS'
(async () => {
  const rest = s => new Promise(r => setTimeout(r, s * 1000)), say = m => NAT.post('log', m);
  for (let i = 0; i < 60 && !one('task', 'web1'); i++) await rest(1);
  DB.put('task', { id: 'pad1', t: 'Sent from the iPad', d: today(), h: '', saw: !!one('task', 'web1') });
  await rest(6); say('saw web item ' + !!one('task', 'web1') + ', whoop days ' + wDays() + ', code ' + SY.code + SY.msg + ', waiting ' + Object.keys(SY.st().out).length + ', font ' + document.fonts.check('16px Figtree'));
  V.sch = 'timer'; go('school'); await rest(3); say('study timer ' + !!document.querySelector('#ft') + ', sidebar hidden ' + document.documentElement.classList.contains('rh')); say('SHOT timer'); await rest(26);
  document.querySelector('#rgrab').click(); await rest(2); say('SHOT bar'); await rest(26);
  V.body = 'sleep'; V.demo = 1;
  V.set = 'ipad'; const fps = async () => { let n = 0, on = 1; const f = () => { n++; on && requestAnimationFrame(f); }; requestAnimationFrame(f); await rest(4); on = 0; return Math.round(n / 4); };
  for (const p of ['body', 'fit', 'today']) { go(p); document.documentElement.classList.remove('rp'); await rest(4); const f = await fps(); say('open ' + page + ', title ' + document.querySelector('#main h1, #main h2')?.textContent + ', cards ' + document.querySelectorAll('#main .pan, #main .card').length + ', frames a second ' + f); say('SHOT ' + p); await rest(40); }
  const t0 = list('task').length; A.gstart({ dataset: { id: 't_pull' } }); await rest(2); const was = !!LV.s; A.lvcan(); await rest(1); say('workout started ' + was + ', cancelled ' + !LV.s);
  for (let i = 0; i < 60 && !one('task', 'web3'); i++) await rest(1); say('later web item ' + !!one('task', 'web3')); say('whoop days ' + wDays() + ', waiting ' + Object.keys(SY.st().out).length + ', today ' + (who().rec ?? 'none')); say('DONE');
})()
JS
)
J2=$(b <<'JS'
setTimeout(() => NAT.post('log', 'after restart: later web item ' + !!one('task', 'web3') + ', own item ' + !!one('task', 'pad1') + ', linked ' + SY.on() + ' ' + SY.code), 5000)
JS
)
for try in 1 2 3; do
  start main -testland YES -testlink "$LINK" -testjs "$J1"
  until_log main "PLANNER ready" 120 && echo "page ready $(date +%T)" && break
  shot "0-stalled-$try"; echo "running: $(t 30 xcrun simctl spawn "$UDID" launchctl list | grep -c vignesh.planner)"
  PID=$(pgrep -f 'Planner.app/Planner' | head -1); [ -n "$PID" ] && t 30 sample "$PID" 3 2>/dev/null | grep -A45 "Call graph" | cut -c1-170 | head -46
  ls -t ~/Library/Logs/DiagnosticReports/ 2>/dev/null | head -5; for f in $(ls -t ~/Library/Logs/DiagnosticReports/Planner* 2>/dev/null | head -1); do grep -m12 -E '"(type|signal|reason|namespace|indicator)"|symbol' "$f" | cut -c1-300; done
done
until_log main "saw web item" 200
api "{\"tool\":\"planner_push\",\"args\":{\"items\":[[\"task\",{\"id\":\"web3\",\"t\":\"Added on the web later\",\"d\":\"$TODAY\",\"h\":\"\",\"u\":$(($(date +%s)*1000))}]]}}" >/dev/null
for p in timer bar body fit today; do until_log main "SHOT $p" 90 && shot "3-$p"; done
until_log main "DONE" 90; sleep 5
echo "FROM IPAD: $(api '{"tool":"planner_pull","args":{"since":0}}' | python3 -c "import json,sys; j=json.load(sys.stdin); print([i[1] for i in j['items'] if i[1]['id']=='pad1'], 'picture', [len(i[1].get('j','')) for i in j['items'] if i[0]=='img'], 'pages', len([1 for i in j['items'] if i[0]=='pg']))")"
start ink -testjs "$J2"; until_log ink "after restart" 200; sleep 8; shot 4-ink
grep -h PLANNER "$OUT"/app-*.log | sort | uniq -c
