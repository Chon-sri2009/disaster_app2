"""Admin dashboard page and key handling (Python standard library only).

The page is static and holds no secret: it asks for the admin key, keeps it in
sessionStorage and sends it as `Authorization: Bearer <key>` to /admin/state and
/admin/station. The key lives in ADMIN_KEY (environment or backend/.env).

What the admin can do: look, and switch a station off (it then reads as "no data").
Nothing here can create, edit or raise an alert or a level.
"""
import hmac
import os
from pathlib import Path

MIN_KEY_LEN = 24


def load_key():
    """The admin key, or None when unset (the admin routes then do not exist)."""
    key = os.environ.get("ADMIN_KEY", "").strip()
    env = Path(__file__).with_name(".env")
    if not key and env.exists():
        for line in env.read_text(encoding="utf-8").splitlines():
            name, _, value = line.partition("=")
            if name.strip() == "ADMIN_KEY":
                key = value.strip()
    return key or None


def authorized(header, key):
    """True only for `Bearer <key>` (constant-time compare)."""
    if not key or not header.startswith("Bearer "):
        return False
    return hmac.compare_digest(
        header[7:].strip().encode("utf-8", "replace"), key.encode("utf-8")
    )


PAGE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Flood data admin</title>
<style>
 body{font:16px/1.4 system-ui,sans-serif;margin:0;padding:16px;max-width:980px;margin-inline:auto;color:#1a1a1a}
 h1{font-size:22px;margin:0 0 4px} h2{font-size:18px;margin:24px 0 8px}
 table{border-collapse:collapse;width:100%} th,td{text-align:left;padding:8px;border-bottom:1px solid #ccc;vertical-align:top}
 button,input{font:inherit;min-height:44px;padding:0 14px} .off{background:#eee;color:#555}
 .tag{font-weight:700} .note{color:#444} #err{color:#a00;font-weight:700}
 .scroll{overflow-x:auto}
</style></head><body>
<h1>Flood data admin</h1>
<p class="note">Observations only. Switching a station off makes it read as "no data" in the app, never as Safe.
 This page cannot create or change an alert.</p>
<form id="login"><label>Admin key <input id="key" type="password" autocomplete="off" required></label>
 <button>Open</button></form>
<p id="err" role="alert"></p>
<div id="main" hidden>
 <p><span id="updated"></span> <button id="refresh" type="button">Refresh</button>
  <button id="logout" type="button" class="off">Sign out</button></p>
 <h2>Sensor stations</h2>
 <div class="scroll"><table><thead><tr><th>Station</th><th>Status</th><th>Band</th><th>Water (cm)</th>
  <th>Last seen (s)</th><th>Recent readings</th><th>Control</th></tr></thead><tbody id="stations"></tbody></table></div>
 <h2>Official alerts (TMD)</h2>
 <p id="alerts"></p>
 <h2>Bangkok road flood stations (BMA) - DEMO simulation</h2>
 <p class="note">DEMO ONLY. BMA's list is loaded here so you can set <b>simulated</b> levels. The app shows them only in a DEMO build, labelled as simulated, by road name, and on the map where the station has a position (stations without one are list-only).
  Source: BMA Drainage Department (weather.bangkok.go.th).</p>
 <p><button id="bma" type="button">Load list from BMA</button> <input id="q" placeholder="Filter road or code" aria-label="Filter">
  <span id="bmaInfo"></span></p>
 <p>Replay a past flood (Bangkok time): <input id="rd" type="date" value="2025-05-10" aria-label="Replay date">
  <input id="rt" type="time" value="19:00" step="300" aria-label="Replay time">
  <button id="replay" type="button">Replay</button> <span id="replayInfo"></span></p>
 <p class="note">Replaces the list below with BMA's recorded depths for that moment (up to 5 cm clear, over 5 to 10 cm mild, over 10 cm severe).
  A faulty or missing reading gets no level.</p>
 <div class="scroll"><table><thead><tr><th>Code</th><th>Road</th><th>Station</th><th>BMA status (real)</th>
  <th>BMA cm</th><th>Simulated level</th></tr></thead><tbody id="roads"></tbody></table></div>
</div>
<script>
const $=id=>document.getElementById(id);
let key=sessionStorage.getItem('adminKey')||'';
function err(m){$('err').textContent=m||''}
async function api(path,opts={}){
  const r=await fetch(path,{...opts,headers:{'Authorization':'Bearer '+key,'Content-Type':'application/json'}});
  if(r.status===401){logout();err('Wrong admin key.');throw 0}
  if(!r.ok){err('Server error '+r.status);throw 0}
  return r.json();
}
function cell(tr,text,cls){const td=document.createElement('td');td.textContent=text;if(cls)td.className=cls;tr.appendChild(td);return td}
let roads=[];
const SIMS=[['','(none)'],['clear','clear'],['mild','mild'],['severe','severe']];
function renderRoads(){
  const q=$('q').value.trim().toLowerCase(),body=$('roads');body.replaceChildren();
  const hit=roads.filter(r=>!q||(r.code+r.road+r.station).toLowerCase().includes(q));
  $('bmaInfo').textContent=roads.length?hit.length+' of '+roads.length+' stations'+' ('+roads.filter(r=>r.sim).length+' simulated, '+roads.filter(r=>r.point).length+' with map position)':'List not loaded.';
  for(const r of hit.slice(0,300)){
    const tr=document.createElement('tr');
    cell(tr,r.code);cell(tr,r.road);cell(tr,r.station);cell(tr,r.status);cell(tr,r.waterCm==null?'':r.waterCm);
    const td=document.createElement('td'),sel=document.createElement('select');
    sel.setAttribute('aria-label','Simulated level for '+r.code);
    for(const [v,l] of SIMS){const o=document.createElement('option');o.value=v;o.textContent=l;sel.appendChild(o)}
    sel.value=r.sim||'';
    sel.onchange=async()=>{r.sim=sel.value||null;
      await api('/admin/bma/sim',{method:'POST',body:JSON.stringify({code:r.code,station:r.station,sim:r.sim})});renderRoads()};
    td.appendChild(sel);tr.appendChild(td);body.appendChild(tr);
  }
}
function render(d){
  roads=d.demoRoads||[];renderRoads();
  $('replayInfo').textContent=d.replayAt?'Showing replay of '+new Date(d.replayAt).toLocaleString('en-GB',{timeZone:'Asia/Bangkok'}):'';
  const body=$('stations');body.replaceChildren();
  for(const s of d.stations){
    const tr=document.createElement('tr');
    cell(tr,s.name+' ('+s.id+')');
    cell(tr,(s.disabled?'\\u26D4 ':s.status==='ok'?'\\u2705 ':'\\u26A0\\uFE0F ')+s.status,'tag');
    cell(tr,s.band);
    cell(tr,s.waterCm==null?'no data':s.waterCm);
    cell(tr,s.lastSeenS==null?'never':s.lastSeenS);
    cell(tr,(s.recent||[]).map(r=>r.status+(r.water==null?'':' '+r.water)).join(', ')||'none');
    const td=document.createElement('td'),b=document.createElement('button');
    b.textContent=s.disabled?'Switch on':'Switch off';
    b.onclick=async()=>{if(!s.disabled&&!confirm('Switch '+s.id+' off? The app will show no data for it.'))return;
      await api('/admin/station',{method:'POST',body:JSON.stringify({id:s.id,disabled:!s.disabled})});load()};
    td.appendChild(b);tr.appendChild(td);body.appendChild(tr);
  }
  const a=d.alerts;
  $('alerts').textContent=!a.enabled?'Poller is not running (start the server with --tmd-feed).'
    :a.generatedAt==null?'No good poll yet (the app gets 503 and shows no data).'
    :a.count+' alerts, last good poll '+a.generatedAt+(a.skippedFiles?'; '+a.skippedFiles+' files skipped, list may be incomplete':'');
  $('updated').textContent='Updated '+new Date().toLocaleTimeString();
}
async function load(){try{render(await api('/admin/state'));err('');$('login').hidden=true;$('main').hidden=false}catch(e){}}
function logout(){key='';sessionStorage.removeItem('adminKey');$('main').hidden=true;$('login').hidden=false}
$('login').onsubmit=e=>{e.preventDefault();key=$('key').value;sessionStorage.setItem('adminKey',key);$('key').value='';load()};
$('q').oninput=renderRoads;
$('bma').onclick=async()=>{$('bma').disabled=true;$('bmaInfo').textContent='Loading...';
  try{await api('/admin/bma/load',{method:'POST',body:'{}'});await load()}catch(e){}finally{$('bma').disabled=false}};
$('replay').onclick=async()=>{$('replay').disabled=true;$('replayInfo').textContent='Loading...';
  try{await api('/admin/bma/replay',{method:'POST',body:JSON.stringify({date:$('rd').value,time:$('rt').value})});await load()}
  catch(e){$('replayInfo').textContent=''}finally{$('replay').disabled=false}};
$('refresh').onclick=load;$('logout').onclick=()=>{logout();err('')};
if(key)load();
</script></body></html>
"""
