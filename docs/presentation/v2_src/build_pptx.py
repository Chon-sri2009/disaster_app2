"""Write the deck as a native, editable PPTX using only the standard library (raw OOXML)."""
import os
import sys
import zipfile
from xml.sax.saxutils import escape
from deck_data import *

LANG = "en-US"  # set to th-TH by --th

EMU = 914400
NS = ('xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
      'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"')


def E(v):
    return int(round(v * EMU))


class Ids:
    def __init__(self):
        self.n = 1

    def next(self):
        self.n += 1
        return self.n


def solid(c):
    return f'<a:solidFill><a:srgbClr val="{c}"/></a:solidFill>'


def ln_xml(color, lw, dash=False, arrow=False):
    if not color:
        return "<a:ln><a:noFill/></a:ln>"
    return (f'<a:ln w="{int(lw * 12700)}" cap="rnd">{solid(color)}'
            + ('<a:prstDash val="dash"/>' if dash else "") + '<a:round/>'
            + ('<a:tailEnd type="triangle" w="med" len="med"/>' if arrow else "") + "</a:ln>")


def nv(ids, name, alt, extra=""):
    i = ids.next()
    d = f' descr="{escape(alt, {chr(34): "&quot;"})}"' if alt else ""
    return i, f'<p:cNvPr id="{i}" name="{escape(name)}"{d}/>'


def xfrm(x, y, w, h, tag="a:xfrm", flip=""):
    return f'<{tag}{flip}><a:off x="{E(x)}" y="{E(y)}"/><a:ext cx="{max(E(w), 0)}" cy="{max(E(h), 0)}"/></{tag}>'


def shape(e, ids):
    t = e["t"]
    if t in ("rect", "ell"):
        geom = "ellipse" if t == "ell" else ("roundRect" if e["r"] else "rect")
        av = ""
        if t == "rect" and e["r"]:
            adj = min(50000, int(e["r"] / min(e["w"], e["h"]) * 100000))
            av = f'<a:avLst><a:gd name="adj" fmla="val {adj}"/></a:avLst>'
        else:
            av = "<a:avLst/>"
        i, c = nv(ids, ("Oval " if t == "ell" else "Rectangle ") + str(ids.n), e["alt"])
        fill = solid(e["fill"]) if e["fill"] else "<a:noFill/>"
        return i, (f'<p:sp><p:nvSpPr>{c}<p:cNvSpPr/><p:nvPr/></p:nvSpPr><p:spPr>{xfrm(e["x"], e["y"], e["w"], e["h"])}'
                   f'<a:prstGeom prst="{geom}">{av}</a:prstGeom>{fill}{ln_xml(e["line"], e["lw"])}</p:spPr>'
                   f'<p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:endParaRPr lang="{LANG}"/></a:p></p:txBody></p:sp>')
    if t == "poly":
        xs = [p[0] for p in e["pts"]]
        ys = [p[1] for p in e["pts"]]
        x0, y0, x1, y1 = min(xs), min(ys), max(xs), max(ys)
        w, h = max(x1 - x0, 0.001), max(y1 - y0, 0.001)
        pts = e["pts"]
        path = f'<a:moveTo><a:pt x="{E(pts[0][0] - x0)}" y="{E(pts[0][1] - y0)}"/></a:moveTo>'
        for px, py in pts[1:]:
            path += f'<a:lnTo><a:pt x="{E(px - x0)}" y="{E(py - y0)}"/></a:lnTo>'
        if e["closed"]:
            path += "<a:close/>"
        fillattr = "" if e["fill"] else ' fill="none"'
        i, c = nv(ids, "Freeform " + str(ids.n), e["alt"])
        fill = solid(e["fill"]) if e["fill"] else "<a:noFill/>"
        return i, (f'<p:sp><p:nvSpPr>{c}<p:cNvSpPr/><p:nvPr/></p:nvSpPr><p:spPr>{xfrm(x0, y0, w, h)}'
                   f'<a:custGeom><a:avLst/><a:gdLst/><a:ahLst/><a:cxnLst/><a:rect l="0" t="0" r="r" b="b"/>'
                   f'<a:pathLst><a:path w="{E(w)}" h="{E(h)}"{fillattr}>{path}</a:path></a:pathLst></a:custGeom>'
                   f'{fill}{ln_xml(e["line"], e["lw"])}</p:spPr>'
                   f'<p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:endParaRPr lang="{LANG}"/></a:p></p:txBody></p:sp>')
    if t == "line":
        x1, y1, x2, y2 = e["x1"], e["y1"], e["x2"], e["y2"]
        flip = ""
        if x2 < x1:
            flip += ' flipH="1"'
        if y2 < y1:
            flip += ' flipV="1"'
        i, c = nv(ids, "Line " + str(ids.n), e["alt"])
        return i, (f'<p:cxnSp><p:nvCxnSpPr>{c}<p:cNvCxnSpPr/><p:nvPr/></p:nvCxnSpPr><p:spPr>'
                   f'{xfrm(min(x1, x2), min(y1, y2), abs(x2 - x1), abs(y2 - y1), flip=flip)}'
                   f'<a:prstGeom prst="line"><a:avLst/></a:prstGeom>{ln_xml(e["color"], e["lw"], e["dash"], e["arrow"])}</p:spPr></p:cxnSp>')
    raise ValueError(t)


def text_shape(e, ids):
    i, c = nv(ids, "TextBox " + str(ids.n), "")
    anchor = {"t": "t", "ctr": "ctr", "b": "b"}[e["anchor"]]
    algn = {"l": "l", "c": "ctr", "r": "r"}[e["al"]]
    lnsp = int(e["sz"] * e["lh"] * 100)
    paras = ""
    for pi, runs in enumerate(e["paras"]):
        spc = f'<a:spcBef><a:spcPts val="{int(e["gap"] * 100)}"/></a:spcBef>' if pi and e["gap"] else ""
        rs = ""
        for txt, st in runs:
            rs += (f'<a:r><a:rPr lang="{LANG}" sz="{int(e["sz"] * 100)}" b="{1 if st.get("b") else 0}" dirty="0">{solid(e["c"])}'
                   f'<a:latin typeface="{FONT}"/><a:cs typeface="{FONT}"/></a:rPr><a:t>{escape(txt)}</a:t></a:r>')
        paras += (f'<a:p><a:pPr algn="{algn}"><a:lnSpc><a:spcPts val="{lnsp}"/></a:lnSpc>{spc}</a:pPr>{rs}</a:p>')
    return i, (f'<p:sp><p:nvSpPr>{c}<p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr><p:spPr>{xfrm(e["x"], e["y"], e["w"], e["h"])}'
               f'<a:prstGeom prst="rect"><a:avLst/></a:prstGeom><a:noFill/></p:spPr>'
               f'<p:txBody><a:bodyPr wrap="square" lIns="0" tIns="0" rIns="0" bIns="0" anchor="{anchor}"><a:noAutofit/></a:bodyPr><a:lstStyle/>{paras}</p:txBody></p:sp>')


def num_shape(e, ids):
    i = ids.next()
    return i, (f'<p:sp><p:nvSpPr><p:cNvPr id="{i}" name="Slide Number Placeholder"/><p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr>'
               f'<p:nvPr><p:ph type="sldNum" sz="quarter" idx="12"/></p:nvPr></p:nvSpPr><p:spPr>{xfrm(e["x"], e["y"], e["w"], e["h"])}</p:spPr>'
               f'<p:txBody><a:bodyPr lIns="0" tIns="0" rIns="0" bIns="0" anchor="ctr"/><a:lstStyle/><a:p><a:pPr algn="r"/>'
               f'<a:fld id="{{B6F15528-21DE-4FAA-801E-634DDDAF4B2B}}" type="slidenum"><a:rPr lang="{LANG}" sz="{e["sz"] * 100}">{solid(e["c"])}'
               f'<a:latin typeface="{FONT}"/><a:cs typeface="{FONT}"/></a:rPr><a:t>‹#›</a:t></a:fld></a:p></p:txBody></p:sp>')


def bbox(e):
    t = e["t"]
    if t == "grp":
        bs = [bbox(k) for k in e["kids"]]
        return (min(b[0] for b in bs), min(b[1] for b in bs), max(b[2] for b in bs), max(b[3] for b in bs))
    if t == "poly":
        xs = [p[0] for p in e["pts"]]; ys = [p[1] for p in e["pts"]]
        return (min(xs), min(ys), max(xs), max(ys))
    if t == "line":
        return (min(e["x1"], e["x2"]), min(e["y1"], e["y2"]), max(e["x1"], e["x2"]), max(e["y1"], e["y2"]))
    return (e["x"], e["y"], e["x"] + e["w"], e["y"] + e["h"])


def table_shape(e, ids):
    i, c = nv(ids, "Table " + str(ids.n), e["alt"])
    tw = sum(e["colw"]); th = sum(e["rowh"])
    grid = "".join(f'<a:gridCol w="{E(w)}"/>' for w in e["colw"])
    rows = ""
    lnsp = int(e["sz"] * 1.1 * 100)
    for ri, row in enumerate(e["rows"]):
        hdr = ri == 0
        fill = e["hdr_fill"] if hdr else (e["first_fill"] if ri == 1 and e["first_fill"] else CARD)
        col = e["hdr_c"] if hdr else INK
        cells = ""
        for cell in row:
            cells += (f'<a:tc><a:txBody><a:bodyPr/><a:lstStyle/><a:p><a:pPr algn="l"><a:lnSpc><a:spcPts val="{lnsp}"/></a:lnSpc></a:pPr>'
                      f'<a:r><a:rPr lang="{LANG}" sz="{e["sz"] * 100}" b="{1 if hdr else 0}" dirty="0">{solid(col)}<a:latin typeface="{FONT}"/><a:cs typeface="{FONT}"/></a:rPr>'
                      f'<a:t>{escape(cell)}</a:t></a:r></a:p></a:txBody>'
                      f'<a:tcPr marL="{E(.15)}" marR="{E(.15)}" marT="0" marB="0" anchor="ctr">'
                      f'<a:lnL w="0"><a:noFill/></a:lnL><a:lnR w="0"><a:noFill/></a:lnR><a:lnT w="0"><a:noFill/></a:lnT>'
                      f'<a:lnB w="12700">{solid(BORDER)}</a:lnB>{solid(fill)}</a:tcPr></a:tc>')
        rows += f'<a:tr h="{E(e["rowh"][ri])}">{cells}</a:tr>'
    return i, (f'<p:graphicFrame><p:nvGraphicFramePr>{c}<p:cNvGraphicFramePr><a:graphicFrameLocks noGrp="1"/></p:cNvGraphicFramePr><p:nvPr/></p:nvGraphicFramePr>'
               f'{xfrm(e["x"], e["y"], tw, th, tag="p:xfrm")}<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/table">'
               f'<a:tbl><a:tblPr firstRow="1"/><a:tblGrid>{grid}</a:tblGrid>{rows}</a:tbl></a:graphicData></a:graphic></p:graphicFrame>')


def render(e, ids, targets):
    """Return xml; record shape id for animated elements in targets[id(e)]."""
    t = e["t"]
    if t == "grp":
        parts, kid_ids = [], []
        for k in e["kids"]:
            _, x = render(k, ids, {})
            parts.append(x)
        x0, y0, x1, y1 = bbox(e)
        gid, c = nv(ids, "Group " + str(ids.n), e["alt"])
        g = (f'<p:grpSp><p:nvGrpSpPr>{c}<p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="{E(x0)}" y="{E(y0)}"/>'
             f'<a:ext cx="{E(x1 - x0)}" cy="{E(y1 - y0)}"/><a:chOff x="{E(x0)}" y="{E(y0)}"/><a:chExt cx="{E(x1 - x0)}" cy="{E(y1 - y0)}"/></a:xfrm></p:grpSpPr>'
             f'{"".join(parts)}</p:grpSp>')
        targets[id(e)] = gid
        return gid, g
    fn = {"text": text_shape, "num": num_shape, "table": table_shape}.get(t, shape)
    i, x = fn(e, ids)
    targets[id(e)] = i
    return i, x


# animation ---------------------------------------------------------------
def effect_xml(ctn, spid, fx, node, delay_ms):
    dur = int(STEP_DUR * 1000)
    cid = lambda: ctn.__next__()
    vis = (f'<p:set><p:cBhvr><p:cTn id="{cid()}" dur="1" fill="hold"><p:stCondLst><p:cond delay="0"/></p:stCondLst></p:cTn>'
           f'<p:tgtEl><p:spTgt spid="{spid}"/></p:tgtEl><p:attrNameLst><p:attrName>style.visibility</p:attrName></p:attrNameLst></p:cBhvr>'
           f'<p:to><p:strVal val="visible"/></p:to></p:set>')
    if fx == "fade":
        pid, sub = 10, 0
        body = vis + (f'<p:animEffect transition="in" filter="fade"><p:cBhvr><p:cTn id="{cid()}" dur="{dur}"/>'
                      f'<p:tgtEl><p:spTgt spid="{spid}"/></p:tgtEl></p:cBhvr></p:animEffect>')
    elif fx == "wipe":
        pid, sub = 22, 8
        body = vis + (f'<p:animEffect transition="in" filter="wipe(left)"><p:cBhvr><p:cTn id="{cid()}" dur="{dur}"/>'
                      f'<p:tgtEl><p:spTgt spid="{spid}"/></p:tgtEl></p:cBhvr></p:animEffect>')
    elif fx == "appear":
        pid, sub = 1, 0
        body = vis
    else:
        raise ValueError(fx)
    return (f'<p:par><p:cTn id="{cid()}" presetID="{pid}" presetClass="entr" presetSubtype="{sub}" fill="hold" nodeType="{node}">'
            f'<p:stCondLst><p:cond delay="{delay_ms}"/></p:stCondLst><p:childTnLst>{body}</p:childTnLst></p:cTn></p:par>')


def timing_xml(els, targets):
    steps = []
    for e in els:
        a = e.get("anim")
        if not a:
            continue
        if a[1] == "after" or not steps:
            steps.append([e])
        else:
            steps[-1].append(e)
    if not steps:
        return ""
    import itertools
    ctn = itertools.count(3)
    t, inner = 0, ""
    for st in steps:
        gid = next(ctn)
        effs = ""
        for k, e in enumerate(st):
            node = "afterEffect" if k == 0 else "withEffect"
            effs += effect_xml(ctn, targets[id(e)], e["anim"][0], node, int(STEP_GAP * 1000) if k == 0 else 0)
        inner += (f'<p:par><p:cTn id="{gid}" fill="hold"><p:stCondLst><p:cond delay="{t}"/></p:stCondLst><p:childTnLst>{effs}</p:childTnLst></p:cTn></p:par>')
        t += int((STEP_DUR + STEP_GAP) * 1000)
    return ('<p:timing><p:tnLst><p:par><p:cTn id="1" dur="indefinite" restart="never" nodeType="tmRoot"><p:childTnLst>'
            '<p:seq concurrent="1" nextAc="seek"><p:cTn id="2" dur="indefinite" nodeType="mainSeq"><p:childTnLst>'
            '<p:par><p:cTn id="900" fill="hold"><p:stCondLst><p:cond delay="indefinite"/><p:cond evt="onBegin" delay="0"><p:tn val="2"/></p:cond></p:stCondLst>'
            f'<p:childTnLst>{inner}</p:childTnLst></p:cTn></p:par>'
            '</p:childTnLst></p:cTn><p:prevCondLst><p:cond evt="onPrev" delay="0"><p:tgtEl><p:sldTgt/></p:tgtEl></p:cond></p:prevCondLst>'
            '<p:nextCondLst><p:cond evt="onNext" delay="0"><p:tgtEl><p:sldTgt/></p:tgtEl></p:cond></p:nextCondLst></p:seq>'
            '</p:childTnLst></p:cTn></p:par></p:tnLst></p:timing>')


TRANS = {"fade": '<p:transition spd="med"><p:fade/></p:transition>',
         "push": '<p:transition spd="med"><p:push dir="l"/></p:transition>'}


def slide_xml(s):
    ids = Ids()
    targets, parts = {}, []
    for e in s["els"]:
        _, x = render(e, ids, targets)
        parts.append(x)
    return (f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:sld {NS}><p:cSld><p:bg><p:bgPr>{solid(s["bg"])}<a:effectLst/></p:bgPr></p:bg>'
            f'<p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/>'
            f'<a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>{"".join(parts)}</p:spTree></p:cSld>'
            f'<p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr>{TRANS[s["trans"]]}{timing_xml(s["els"], targets)}</p:sld>')


def notes_xml(text_):
    paras = "".join(f'<a:p><a:r><a:rPr lang="{LANG}" dirty="0"/><a:t>{escape(p)}</a:t></a:r></a:p>' for p in text_.split("\n") if p) or '<a:p><a:endParaRPr lang="{LANG}"/></a:p>'
    return (f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:notes {NS}><p:cSld><p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>'
            '<p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>'
            '<p:sp><p:nvSpPr><p:cNvPr id="2" name="Slide Image Placeholder 1"/><p:cNvSpPr><a:spLocks noGrp="1" noRot="1" noChangeAspect="1"/></p:cNvSpPr><p:nvPr><p:ph type="sldImg"/></p:nvPr></p:nvSpPr><p:spPr/></p:sp>'
            '<p:sp><p:nvSpPr><p:cNvPr id="3" name="Notes Placeholder 2"/><p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr><p:nvPr><p:ph type="body" idx="1"/></p:nvPr></p:nvSpPr><p:spPr/>'
            f'<p:txBody><a:bodyPr/><a:lstStyle/>{paras}</p:txBody></p:sp></p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:notes>')


def theme_xml(name):
    f_ = (f'<a:latin typeface="{FONT}"/><a:ea typeface=""/><a:cs typeface="{FONT}"/>')
    clr = "".join(f'<a:{n}><a:srgbClr val="{v}"/></a:{n}>' for n, v in [
        ("dk2", NAVY), ("lt2", OFF), ("accent1", TEAL), ("accent2", WARN), ("accent3", SAFE), ("accent4", WATCH), ("accent5", DANGER), ("accent6", TEAL_L),
        ("hlink", TEAL_D), ("folHlink", MUTED)])
    return (f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="{name}"><a:themeElements>'
            f'<a:clrScheme name="Deck"><a:dk1><a:srgbClr val="{INK}"/></a:dk1><a:lt1><a:srgbClr val="FFFFFF"/></a:lt1>{clr}</a:clrScheme>'
            f'<a:fontScheme name="Sarabun"><a:majorFont>{f_}</a:majorFont><a:minorFont>{f_}</a:minorFont></a:fontScheme>'
            '<a:fmtScheme name="Flat"><a:fillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:fillStyleLst>'
            '<a:lnStyleLst><a:ln w="9525"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln><a:ln w="19050"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln><a:ln w="28575"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln></a:lnStyleLst>'
            '<a:effectStyleLst><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle></a:effectStyleLst>'
            '<a:bgFillStyleLst><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:bgFillStyleLst></a:fmtScheme>'
            '</a:themeElements></a:theme>')


GRP0 = ('<p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr><p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/>'
        '<a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>')
SLDNUM_PH = lambda idx: (f'<p:sp><p:nvSpPr><p:cNvPr id="2" name="Slide Number Placeholder 1"/><p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr>'
                         f'<p:nvPr><p:ph type="sldNum" sz="quarter" idx="{idx}"/></p:nvPr></p:nvSpPr><p:spPr><a:xfrm><a:off x="{E(12.0)}" y="{E(7.0)}"/><a:ext cx="{E(.9)}" cy="{E(.38)}"/></a:xfrm>'
                         f'<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr><p:txBody><a:bodyPr/><a:lstStyle><a:lvl1pPr algn="r"><a:defRPr sz="1600"/></a:lvl1pPr></a:lstStyle>'
                         '<a:p><a:fld id="{B6F15528-21DE-4FAA-801E-634DDDAF4B2B}" type="slidenum"><a:rPr lang="en-US"/><a:t>‹#›</a:t></a:fld></a:p></p:txBody></p:sp>')


def write(S, path):
    n = len(S)
    CT = "application/vnd.openxmlformats-officedocument.presentationml"
    files = {}
    ov = [('/ppt/presentation.xml', CT + '.presentation.main+xml'), ('/ppt/slideMasters/slideMaster1.xml', CT + '.slideMaster+xml'),
          ('/ppt/slideLayouts/slideLayout1.xml', CT + '.slideLayout+xml'), ('/ppt/theme/theme1.xml', 'application/vnd.openxmlformats-officedocument.theme+xml'),
          ('/ppt/theme/theme2.xml', 'application/vnd.openxmlformats-officedocument.theme+xml'), ('/ppt/notesMasters/notesMaster1.xml', CT + '.notesMaster+xml'),
          ('/ppt/presProps.xml', CT + '.presProps+xml'), ('/ppt/viewProps.xml', CT + '.viewProps+xml'), ('/ppt/tableStyles.xml', CT + '.tableStyles+xml'),
          ('/docProps/core.xml', 'application/vnd.openxmlformats-package.core-properties+xml'), ('/docProps/app.xml', 'application/vnd.openxmlformats-officedocument.extended-properties+xml')]
    for i in range(1, n + 1):
        ov.append((f'/ppt/slides/slide{i}.xml', CT + '.slide+xml'))
        ov.append((f'/ppt/notesSlides/notesSlide{i}.xml', CT + '.notesSlide+xml'))
    files['[Content_Types].xml'] = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>'
        + "".join(f'<Override PartName="{a}" ContentType="{b}"/>' for a, b in ov) + '</Types>')
    R = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
    rel = lambda items: ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
                         + "".join(f'<Relationship Id="{i}" Type="{t}" Target="{g}"/>' for i, t, g in items) + '</Relationships>')
    files['_rels/.rels'] = rel([("rId1", R + "/officeDocument", "ppt/presentation.xml"),
                               ("rId2", "http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties", "docProps/core.xml"),
                               ("rId3", R + "/extended-properties", "docProps/app.xml")])
    files['docProps/core.xml'] = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
        'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
        '<dc:title>Disaster Alert &amp; Rescue</dc:title><dc:creator></dc:creator></cp:coreProperties>')
    files['docProps/app.xml'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties"><Application>Microsoft Office PowerPoint</Application></Properties>'
    sld_ids = "".join(f'<p:sldId id="{255 + i}" r:id="rId{i + 10}"/>' for i in range(1, n + 1))
    files['ppt/presentation.xml'] = (f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:presentation {NS}><p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst>'
        f'<p:notesMasterIdLst><p:notesMasterId r:id="rId2"/></p:notesMasterIdLst><p:sldIdLst>{sld_ids}</p:sldIdLst><p:sldSz cx="12192000" cy="6858000"/><p:notesSz cx="6858000" cy="9144000"/>'
        f'<p:defaultTextStyle><a:lvl1pPr><a:defRPr sz="2400"><a:latin typeface="{FONT}"/></a:defRPr></a:lvl1pPr></p:defaultTextStyle></p:presentation>')
    files['ppt/_rels/presentation.xml.rels'] = rel([("rId1", R + "/slideMaster", "slideMasters/slideMaster1.xml"), ("rId2", R + "/notesMaster", "notesMasters/notesMaster1.xml"),
        ("rId3", R + "/presProps", "presProps.xml"), ("rId4", R + "/viewProps", "viewProps.xml"), ("rId5", R + "/theme", "theme/theme1.xml"), ("rId6", R + "/tableStyles", "tableStyles.xml")]
        + [(f"rId{i + 10}", R + "/slide", f"slides/slide{i}.xml") for i in range(1, n + 1)])
    files['ppt/presProps.xml'] = f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:presentationPr {NS}/>'
    files['ppt/viewProps.xml'] = f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:viewPr {NS}><p:normalViewPr><p:restoredLeft sz="15620"/><p:restoredTop sz="94660"/></p:normalViewPr></p:viewPr>'
    files['ppt/tableStyles.xml'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><a:tblStyleLst xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" def="{5C22544A-7EE6-4342-B048-85BDC9FD1C3A}"/>'
    files['ppt/theme/theme1.xml'] = theme_xml("Deck")
    files['ppt/theme/theme2.xml'] = theme_xml("Notes")
    clrmap = '<p:clrMap bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"/>'
    files['ppt/slideMasters/slideMaster1.xml'] = (f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:sldMaster {NS}><p:cSld><p:bg><p:bgPr>{solid(OFF)}<a:effectLst/></p:bgPr></p:bg>'
        f'<p:spTree>{GRP0}{SLDNUM_PH(4)}</p:spTree></p:cSld>{clrmap}<p:sldLayoutIdLst><p:sldLayoutId id="2147483649" r:id="rId1"/></p:sldLayoutIdLst>'
        '<p:txStyles><p:titleStyle><a:lvl1pPr><a:defRPr sz="3400" b="1"/></a:lvl1pPr></p:titleStyle><p:bodyStyle><a:lvl1pPr><a:defRPr sz="2400"/></a:lvl1pPr></p:bodyStyle>'
        '<p:otherStyle><a:lvl1pPr><a:defRPr sz="2400"/></a:lvl1pPr></p:otherStyle></p:txStyles></p:sldMaster>')
    files['ppt/slideMasters/_rels/slideMaster1.xml.rels'] = rel([("rId1", R + "/slideLayout", "../slideLayouts/slideLayout1.xml"), ("rId2", R + "/theme", "../theme/theme1.xml")])
    files['ppt/slideLayouts/slideLayout1.xml'] = (f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:sldLayout {NS} type="blank" preserve="1"><p:cSld name="Blank">'
        f'<p:spTree>{GRP0}{SLDNUM_PH(12)}</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sldLayout>')
    files['ppt/slideLayouts/_rels/slideLayout1.xml.rels'] = rel([("rId1", R + "/slideMaster", "../slideMasters/slideMaster1.xml")])
    files['ppt/notesMasters/notesMaster1.xml'] = (f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><p:notesMaster {NS}><p:cSld><p:bg><p:bgPr>{solid("FFFFFF")}<a:effectLst/></p:bgPr></p:bg><p:spTree>{GRP0}'
        '<p:sp><p:nvSpPr><p:cNvPr id="2" name="Slide Image Placeholder 1"/><p:cNvSpPr><a:spLocks noGrp="1" noRot="1" noChangeAspect="1"/></p:cNvSpPr><p:nvPr><p:ph type="sldImg" idx="2"/></p:nvPr></p:nvSpPr>'
        '<p:spPr><a:xfrm><a:off x="685800" y="1143000"/><a:ext cx="5486400" cy="3086100"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom><a:noFill/><a:ln w="12700"><a:solidFill><a:prstClr val="black"/></a:solidFill></a:ln></p:spPr></p:sp>'
        '<p:sp><p:nvSpPr><p:cNvPr id="3" name="Notes Placeholder 2"/><p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr><p:nvPr><p:ph type="body" sz="quarter" idx="3"/></p:nvPr></p:nvSpPr>'
        '<p:spPr><a:xfrm><a:off x="685800" y="4400550"/><a:ext cx="5486400" cy="3600450"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></p:spPr>'
        '<p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:pPr lvl="0"/><a:r><a:rPr lang="en-US"/><a:t>Click to edit Master text styles</a:t></a:r></a:p></p:txBody></p:sp>'
        f'</p:spTree></p:cSld>{clrmap}<p:notesStyle><a:lvl1pPr><a:defRPr sz="1200"/></a:lvl1pPr></p:notesStyle></p:notesMaster>')
    files['ppt/notesMasters/_rels/notesMaster1.xml.rels'] = rel([("rId1", R + "/theme", "../theme/theme2.xml")])
    for i, s in enumerate(S, 1):
        files[f'ppt/slides/slide{i}.xml'] = slide_xml(s)
        files[f'ppt/slides/_rels/slide{i}.xml.rels'] = rel([("rId1", R + "/slideLayout", "../slideLayouts/slideLayout1.xml"), ("rId2", R + "/notesSlide", f"../notesSlides/notesSlide{i}.xml")])
        files[f'ppt/notesSlides/notesSlide{i}.xml'] = notes_xml(s["notes"])
        files[f'ppt/notesSlides/_rels/notesSlide{i}.xml.rels'] = rel([("rId1", R + "/notesMaster", "../notesMasters/notesMaster1.xml"), ("rId2", R + "/slide", f"../slides/slide{i}.xml")])
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr('[Content_Types].xml', files.pop('[Content_Types].xml'))
        for k, v in files.items():
            z.writestr(k, v)


if __name__ == "__main__":
    th = "--th" in sys.argv
    if th:
        from deck_th import build_th
        S, _ = build_th()
        LANG = "th-TH"
    else:
        S = build()
    probs = check_deck(S)
    if probs:
        print(chr(10).join(probs)); sys.exit(1)
    out = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "disaster-app-deck.v2.th.pptx" if th else "disaster-app-deck.v2.pptx"))
    write(S, out)
    # well-formedness
    import xml.dom.minidom
    with zipfile.ZipFile(out) as z:
        for nme in z.namelist():
            xml.dom.minidom.parseString(z.read(nme))
    print("wrote", out)
