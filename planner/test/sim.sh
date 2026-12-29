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
api "{\"tool\":\"planner_push\",\"args\":{\"items\":[[\"set\",{\"id\":\"main\",\"name\":\"Vignesh\",\"off\":1,\"theme\":\"bridge\",\"u\":$NOW}],[\"task\",{\"id\":\"web1\",\"t\":\"Sent from the web\",\"d\":\"$TODAY\",\"h\":\"23:30\",\"u\":$NOW}],[\"task\",{\"id\":\"web2\",\"t\":\"Econ IA draft\",\"d\":\"$TODAY\",\"h\":\"\",\"sub\":\"Economics HL\",\"u\":$NOW}]]}}"; echo
UDID=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices']; l=[(rt,x) for rt,v in d.items() if 'iOS' in rt for x in v if x['name'].startswith('iPad')]
p=[x for x in l if '11-inch' in x[1]['name']] or l
print(p[-1][1]['udid'])"); echo "iPad $UDID"
t 400 xcrun simctl bootstatus "$UDID" -b >/dev/null; t 300 xcrun simctl install "$UDID" "$APP"
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 >/dev/null 2>&1
b() { printf %s "$1" | base64 | tr -d '\n'; }
go() { t 30 xcrun simctl terminate "$UDID" com.vignesh.planner >/dev/null 2>&1; sleep 1; t 90 xcrun simctl launch --stdout="$OUT/app-$1.log" "$UDID" com.vignesh.planner "${@:2}"; }
shot() { t 90 xcrun simctl io "$UDID" screenshot "$OUT/$1.png" >/dev/null 2>&1; }
go first -testlink "$(b "$HUB")" -testjs "$(b "setTimeout(()=>{const ok=!!one('task','web1');DB.put('task',{id:'pad1',t:'Sent from the iPad',d:today(),h:'',saw:ok});NAT.post('log','saw web item '+ok+' whoop days '+wDays()+' code '+SY.code+SY.msg+' font '+document.fonts.check('16px Geist')+' gl '+!!document.createElement('canvas').getContext('webgl2'))},25000)")"
sleep 75; shot 1-today
echo "FROM IPAD: $(api '{"tool":"planner_pull","args":{"since":0}}' | python3 -c "import json,sys; j=json.load(sys.stdin); print([i[1] for i in j['items'] if i[1]['id']=='pad1'])")"
api "{\"tool\":\"planner_push\",\"args\":{\"items\":[[\"task\",{\"id\":\"web3\",\"t\":\"Added on the web later\",\"d\":\"$TODAY\",\"h\":\"\",\"u\":$(($(date +%s)*1000))}]]}}" >/dev/null; sleep 25; shot 2-later
go second -testjs "$(b "setTimeout(()=>NAT.post('log','after restart '+JSON.stringify([!!one('task','web3'),!!one('task','pad1'),SY.on(),SY.code])),9000)")"; sleep 30
for p in school body money week settings; do go $p -testland YES -testjs "$(b "go('$p')")"; sleep 24; shot 3-$p; done
go ink -testink YES; sleep 30; shot 4-ink
cat "$OUT"/app-*.log | grep PLANNER
