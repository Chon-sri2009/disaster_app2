"""Render deck_data slides to one self-contained HTML file (preview that matches the PPTX)."""
import html
import sys
import os
from deck_data import *

PX = 100.0          # stage px per inch
PT = PX / 72.0      # stage px per point
BASE_DELAY = 0.6    # s: after the slide transition ends


def f(v):
    return f"{v * PX:.1f}"


def assign_anim(els):
    """Return {id(el): (delay, dur, fx)} using the same step rules as the PPTX timeline."""
    steps = []
    for e in els:
        a = e.get("anim")
        if not a:
            continue
        if a[1] == "after" or not steps:
            steps.append([e])
        else:
            steps[-1].append(e)
    out, t = {}, BASE_DELAY
    for st in steps:
        t += STEP_GAP
        for e in st:
            out[id(e)] = (t, STEP_DUR, e["anim"][0])
        t += STEP_DUR
    return out


def anim_attrs(e, amap):
    if id(e) not in amap:
        return "", ""
    d, du, fx = amap[id(e)]
    return f' anim" data-fx="{fx}" style="--delay:{d:.2f}s;--dur:{du:.2f}s', ""


def render_el(e, amap, n):
    cls, _ = anim_attrs(e, amap)
    t = e["t"]
    if t == "grp":
        inner = "".join(render_el(k, {}, n) for k in e["kids"])
        return f'<div class="g{cls}" role="img" aria-label="{html.escape(e["alt"])}">{inner}</div>' if not cls else \
            f'<div class="g{cls}" role="img" aria-label="{html.escape(e["alt"])}">{inner}</div>'
    if t == "rect":
        st = f"left:{f(e['x'])}px;top:{f(e['y'])}px;width:{f(e['w'])}px;height:{f(e['h'])}px;"
        if e["fill"]:
            st += f"background:#{e['fill']};"
        if e["line"]:
            st += f"border:{e['lw'] * PT:.2f}px solid #{e['line']};box-sizing:border-box;"
        if e["r"]:
            st += f"border-radius:{f(e['r'])}px;"
        return f'<div class="s{cls}" style="{st}" aria-hidden="true"></div>' if not cls else _merge(cls, st, "s")
    if t == "ell":
        st = f"left:{f(e['x'])}px;top:{f(e['y'])}px;width:{f(e['w'])}px;height:{f(e['h'])}px;border-radius:50%;"
        if e["fill"]:
            st += f"background:#{e['fill']};"
        if e["line"]:
            st += f"border:{e['lw'] * PT:.2f}px solid #{e['line']};box-sizing:border-box;"
        return f'<div class="s{cls}" style="{st}" aria-hidden="true"></div>' if not cls else _merge(cls, st, "s")
    if t in ("poly", "line"):
        if t == "poly":
            pts = e["pts"]
            d = "M" + " L".join(f"{x * PX:.1f},{y * PX:.1f}" for x, y in pts) + (" Z" if e["closed"] else "")
            fill = f"#{e['fill']}" if e["fill"] else "none"
            stroke = f"#{e['line']}" if e["line"] else "none"
            sw, extra = e["lw"] * PT, ""
        else:
            x1, y1, x2, y2 = (e[k] * PX for k in ("x1", "y1", "x2", "y2"))
            d = f"M{x1:.1f},{y1:.1f} L{x2:.1f},{y2:.1f}"
            fill, stroke, sw = "none", f"#{e['color']}", e["lw"] * PT
            extra = ' stroke-dasharray="8 6"' if e["dash"] else ""
            if e["arrow"]:
                import math
                ang = math.atan2(y2 - y1, x2 - x1)
                hl, hw = sw * 3.2, sw * 2.2
                bx, by = x2 - math.cos(ang) * hl, y2 - math.sin(ang) * hl
                px, py = -math.sin(ang) * hw / 2, math.cos(ang) * hw / 2
                d += f" M{x2:.1f},{y2:.1f} L{bx + px:.1f},{by + py:.1f} L{bx - px:.1f},{by - py:.1f} Z"
                # head is filled, shaft stroked: draw head as a second path
                head = f'<path d="M{x2:.1f},{y2:.1f} L{bx + px:.1f},{by + py:.1f} L{bx - px:.1f},{by - py:.1f} Z" fill="#{e["color"]}"/>'
                shaft = f'<path d="M{x1:.1f},{y1:.1f} L{bx:.1f},{by:.1f}" fill="none" stroke="#{e["color"]}" stroke-width="{sw:.2f}"/>'
                return f'<svg class="v{cls}" viewBox="0 0 1333 750" aria-hidden="true">{shaft}{head}</svg>'
        return (f'<svg class="v{cls}" viewBox="0 0 1333 750" aria-hidden="true"><path d="{d}" fill="{fill}" stroke="{stroke}" '
                f'stroke-width="{sw:.2f}" stroke-linejoin="round" stroke-linecap="round"{extra}/></svg>')
    if t == "text":
        return render_text(e, cls)
    if t == "num":
        return (f'<div class="t num" style="left:{f(e["x"])}px;top:{f(e["y"])}px;width:{f(e["w"])}px;height:{f(e["h"])}px;'
                f'font-size:{e["sz"] * PT:.2f}px;line-height:{e["sz"] * 1.2 * PT:.2f}px;color:#{e["c"]};text-align:right">{n}</div>')
    if t == "table":
        return render_table(e)
    raise ValueError(t)


def _merge(cls, st, base):
    # cls looks like: ' anim" data-fx="fade" style="--delay:..;--dur:..'  -> fold the element style in
    head, style = cls.split(' style="')
    return f'<div class="{base}{head}" style="{style};{st}" aria-hidden="true"></div>'


def render_text(e, cls):
    sz, lh = e["sz"], e["lh"]
    anchor = {"t": "flex-start", "ctr": "center", "b": "flex-end"}[e["anchor"]]
    paras = []
    for i, runs in enumerate(e["paras"]):
        spans = "".join(
            f'<span style="{"font-weight:700;" if r[1].get("b") else ""}">{html.escape(r[0])}</span>' for r in runs)
        paras.append(f'<p style="margin:{(e["gap"] * PT if i else 0):.1f}px 0 0">{spans}</p>')
    st = (f"left:{f(e['x'])}px;top:{f(e['y'])}px;width:{f(e['w'])}px;height:{f(e['h'])}px;"
          f"font-size:{sz * PT:.2f}px;line-height:{sz * lh * PT:.2f}px;color:#{e['c']};text-align:{ {'l': 'left', 'c': 'center', 'r': 'right'}[e['al']] };"
          f"justify-content:{anchor};")
    if e["b"] if "b" in e else False:
        st += "font-weight:700;"
    bold = ""
    if cls:
        head, style = cls.split(' style="')
        return f'<div class="t{head}" style="{style};{st}"{bold}>{"".join(paras)}</div>'
    return f'<div class="t" style="{st}">{"".join(paras)}</div>'


def render_table(e):
    out, y = [], e["y"]
    xs = [e["x"]]
    for w in e["colw"]:
        xs.append(xs[-1] + w)
    lh = e["sz"] * 1.1 * PT
    for ri, row in enumerate(e["rows"]):
        h = e["rowh"][ri]
        hdr = ri == 0
        fill = e["hdr_fill"] if hdr else (e["first_fill"] if ri == 1 and e["first_fill"] else CARD)
        col = e["hdr_c"] if hdr else INK
        for ci, cell in enumerate(row):
            out.append(f'<div class="t cell" style="left:{f(xs[ci])}px;top:{f(y)}px;width:{f(e["colw"][ci])}px;height:{f(h)}px;'
                       f'background:#{fill};color:#{col};font-size:{e["sz"] * PT:.2f}px;line-height:{lh:.2f}px;'
                       f'font-weight:{700 if hdr else 400};border-bottom:1px solid #{BORDER};'
                       f'padding:0 {f(.15)}px;justify-content:center">{html.escape(cell)}</div>')
        y += h
    return f'<div class="tbl" role="table" aria-label="{html.escape(e["alt"])}">{"".join(out)}</div>'


CSS = """
:root{--navy:#0B1F3A;--off:#F6F1E7;--ink:#14233A}
*{box-sizing:border-box}
html,body{margin:0;height:100%;background:#050d1a;overflow:hidden;font-family:'Sarabun',Arial,sans-serif}
body.arial,body.arial *{font-family:Arial,sans-serif !important}
.deck{position:fixed;inset:0}
.slide{position:absolute;inset:0;visibility:hidden;opacity:0}
.slide.cur{visibility:visible;opacity:1;z-index:2}
.slide.out{visibility:visible;z-index:1}
.stage{position:absolute;left:50%;top:50%;width:1333px;height:750px;overflow:hidden;transform-origin:50% 50%}
.stage>*,.g>*{position:absolute}
.g{left:0;top:0;width:1333px;height:750px}
.v{left:0;top:0;width:1333px;height:750px;overflow:visible}
.t{display:flex;flex-direction:column;overflow:visible;white-space:normal;margin:0;padding:0}
.t p{margin:0}
.cell{position:absolute}
.tbl{position:absolute;left:0;top:0}
.anim{opacity:0}
.cur .anim{opacity:1;transition:opacity var(--dur) linear var(--delay)}
.cur .anim[data-fx=wipe]{animation:wipe var(--dur) linear var(--delay) both;opacity:1}
.cur .anim[data-fx=wipe]{transition:none}
@keyframes wipe{from{clip-path:inset(0 100% 0 0);opacity:1}to{clip-path:inset(0 0 0 0);opacity:1}}
.cur.fade-in{animation:fadein .5s linear both}
.cur.push-in{animation:pushin .5s ease-out both}
.out.push-out{animation:pushout .5s ease-out both}
@keyframes fadein{from{opacity:0}to{opacity:1}}
@keyframes pushin{from{transform:translateX(100%)}to{transform:none}}
@keyframes pushout{from{transform:none}to{transform:translateX(-100%)}}
.hud{position:fixed;left:12px;bottom:10px;z-index:9;color:#9fb3c8;font:14px Arial,sans-serif;opacity:.0;transition:opacity .3s}
body:hover .hud{opacity:.85}
.notes{display:none;position:fixed;left:0;right:0;bottom:0;z-index:10;max-height:35vh;overflow:auto;background:#0b1f3a;color:#fff;padding:12px 24px;font:16px/1.4 Arial,sans-serif;white-space:pre-wrap}
body.shownotes .notes.on{display:block}
body.all{overflow:auto}
body.all .deck{position:static}
body.all .slide{position:relative;visibility:visible;opacity:1;height:auto;width:min(1200px,94vw);aspect-ratio:16/9;margin:18px auto;inset:auto}
body.all .stage{left:0;top:0;transform-origin:0 0}
body.all .anim{opacity:1 !important;transition:none !important;animation:none !important;clip-path:none !important}
@media (prefers-reduced-motion:reduce){.cur.fade-in,.cur.push-in,.out.push-out{animation:none}.cur .anim,.cur .anim[data-fx=wipe]{animation:none;transition:none;opacity:1}}
"""

JS = """
(function(){
var slides=[].slice.call(document.querySelectorAll('.slide')),cur=-1,all=location.hash==='#all'||/[?&]all/.test(location.search);
if(/[?&]arial/.test(location.search))document.body.classList.add('arial');
function fit(){slides.forEach(function(s){var st=s.querySelector('.stage');
 var w=all?s.clientWidth:innerWidth,h=all?s.clientHeight:innerHeight,k=Math.min(w/1333,h/750);
 st.style.transform=all?'scale('+k+')':'translate(-50%,-50%) scale('+k+')';
 if(all){st.style.left='0';st.style.top='0';}else{st.style.left='50%';st.style.top='50%';}
 st.style.marginLeft=all?'0':'0';});}
function replay(el){var a=el.querySelectorAll('.anim');a.forEach(function(x){x.style.animation='none';x.style.transition='none';x.style.opacity=0;});void el.offsetWidth;a.forEach(function(x){x.style.animation='';x.style.transition='';x.style.opacity='';});}
function show(n,dir){n=Math.max(0,Math.min(slides.length-1,n));if(n===cur)return;
 var prev=cur>=0?slides[cur]:null,s=slides[n],tr=s.getAttribute('data-trans');
 slides.forEach(function(x){x.classList.remove('cur','out','fade-in','push-in','push-out');});
 if(prev&&dir>=0&&tr==='push'){prev.classList.add('out','push-out');}
 s.classList.add('cur',tr==='push'&&dir>=0?'push-in':'fade-in');replay(s);cur=n;
 history.replaceState(null,'','#'+(n+1));document.querySelector('.hud').textContent=(n+1)+' / '+slides.length+'   arrows / space / click: move   N: notes   A: overview';
 document.querySelectorAll('.notes').forEach(function(x,i){x.classList.toggle('on',i===n);});}
function enterAll(){all=true;document.body.classList.add('all');slides.forEach(function(s){s.classList.add('cur');});fit();}
if(all){enterAll();addEventListener('resize',fit);return;}
addEventListener('resize',fit);fit();
addEventListener('keydown',function(e){var k=e.key;
 if(k==='ArrowRight'||k===' '||k==='PageDown'||k==='Enter')show(cur+1,1);
 else if(k==='ArrowLeft'||k==='PageUp'||k==='Backspace')show(cur-1,-1);
 else if(k==='Home')show(0,-1);else if(k==='End')show(slides.length-1,1);
 else if(k==='a'||k==='A')enterAll();
 else if(k==='n'||k==='N')document.body.classList.toggle('shownotes');
 else if(k==='f'||k==='F'){document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen();}});
var tx=null;addEventListener('touchstart',function(e){tx=e.touches[0].clientX;});
addEventListener('touchend',function(e){if(tx===null)return;var d=e.changedTouches[0].clientX-tx;if(Math.abs(d)>40)show(cur+(d<0?1:-1),d<0?1:-1);tx=null;});
addEventListener('click',function(e){if(e.clientX>innerWidth*.2)show(cur+1,1);else show(cur-1,-1);});
var h=parseInt(location.hash.slice(1),10);show(isNaN(h)?0:h-1,1);
})();
"""


def build_html(S, lang="en"):
    secs, notes = [], []
    for s in S:
        amap = assign_anim(s["els"])
        body = "".join(render_el(e, amap, s["n"]) for e in s["els"])
        label = s.get("title") or ("Title" if s["n"] == 1 else "Close")
        secs.append(f'<section class="slide" data-trans="{s["trans"]}" aria-label="Slide {s["n"]}: {html.escape(label)}">'
                    f'<div class="stage" style="background:#{s["bg"]}">{body}</div></section>')
        notes.append(f'<aside class="notes" aria-label="Speaker notes">{html.escape(s["notes"])}</aside>')
    return ("<!doctype html><html lang=\"" + lang + "\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">"
            "<title>Disaster Alert &amp; Rescue</title>"
            "<link rel=\"preconnect\" href=\"https://fonts.googleapis.com\"><link rel=\"preconnect\" href=\"https://fonts.gstatic.com\" crossorigin>"
            "<link href=\"https://fonts.googleapis.com/css2?family=Sarabun:wght@400;700&display=swap\" rel=\"stylesheet\">"
            f"<style>{CSS}</style></head><body><main class=\"deck\">{''.join(secs)}</main>"
            f"{''.join(notes)}<div class=\"hud\" aria-hidden=\"true\"></div><script>{JS}</script></body></html>")


if __name__ == "__main__":
    th = "--th" in sys.argv
    if th:
        from deck_th import build_th
        S, _ = build_th()
    else:
        S = build()
    probs = check_deck(S)
    if probs:
        print(chr(10).join(probs))
        sys.exit(1)
    out = os.path.join(os.path.dirname(__file__), "..", "disaster-app-deck.v2.th.html" if th else "disaster-app-deck.v2.html")
    open(out, "w", encoding="utf-8").write(build_html(S, "th" if th else "en"))
    print("wrote", os.path.abspath(out))
