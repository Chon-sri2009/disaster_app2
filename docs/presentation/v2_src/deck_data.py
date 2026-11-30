"""Single source of layout for the v2 deck. Both the HTML preview and the PPTX
writer read the slide list built here, so the two cannot drift apart.

Units: inches on a 13.333 x 7.5 slide. Text sizes in points.
Only flat shapes: rect, ellipse, polygon/polyline, line, text, group, table.
"""
import math
import random

W, H = 13.333, 7.5
FONT, FALLBACK = "Sarabun", "Arial"

# palette ---------------------------------------------------------------
NAVY, NAVY_BACK, NAVY_FRONT = "0B1F3A", "17406F", "08162B"
TEAL, TEAL_D, TEAL_L = "0E7C86", "0B6B74", "5FD3CB"
OFF, INK, MUTED, CARD, BORDER = "F6F1E7", "14233A", "4A5566", "FFFFFF", "D9D1BE"
WHITE = "FFFFFF"
SAFE, WATCH, WARN, DANGER = "4CC38A", "F5B731", "F28C28", "D63B3B"
WAVE_BAND_A, WAVE_BAND_B = "D6E9E8", "BFDCDA"
TRACK = "E4DDCB"
GRID_DARK = "12305A"

STEP_DUR = 0.4   # seconds per effect
STEP_GAP = 0.1   # pause before each After Previous step


def _lum(h):
    def ch(i):
        v = int(h[i:i + 2], 16) / 255
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    return 0.2126 * ch(0) + 0.7152 * ch(2) + 0.0722 * ch(4)


def contrast(a, b):
    la, lb = sorted((_lum(a), _lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


# element constructors ----------------------------------------------------
def rect(x, y, w, h, fill=None, line=None, lw=1.0, r=0.0, alt="", anim=None):
    return dict(t="rect", x=x, y=y, w=w, h=h, fill=fill, line=line, lw=lw, r=r, alt=alt, anim=anim)


def ell(x, y, w, h, fill=None, line=None, lw=1.0, alt="", anim=None):
    return dict(t="ell", x=x, y=y, w=w, h=h, fill=fill, line=line, lw=lw, alt=alt, anim=anim)


def poly(pts, fill=None, line=None, lw=1.0, closed=True, alt="", anim=None):
    return dict(t="poly", pts=pts, fill=fill, line=line, lw=lw, closed=closed, alt=alt, anim=anim)


def line(x1, y1, x2, y2, color=INK, lw=1.0, arrow=False, dash=False, alt="", anim=None):
    return dict(t="line", x1=x1, y1=y1, x2=x2, y2=y2, color=color, lw=lw, arrow=arrow, dash=dash, alt=alt, anim=anim)


def group(kids, alt="", anim=None):
    return dict(t="grp", kids=kids, alt=alt, anim=anim)


def _runs(s, base):
    """'a **b** c' -> runs; bold toggles on **."""
    out, bold = [], False
    for i, part in enumerate(s.split("**")):
        if part:
            out.append((part, dict(base, b=base.get("b", False) or (i % 2 == 1))))
    return out


def text(x, y, w, h, s, sz=24, c=INK, b=False, al="l", anchor="t", on=OFF, lh=1.2, gap=0, anim=None, alt=""):
    """s: str or list of str (paragraphs). '**x**' marks bold runs."""
    paras = s if isinstance(s, list) else [s]
    base = dict(b=b)
    return dict(t="text", x=x, y=y, w=w, h=h, paras=[_runs(p, base) for p in paras], sz=sz, c=c, al=al,
                anchor=anchor, on=on, lh=lh, gap=gap, anim=anim, alt=alt)


def table(x, y, colw, rows, rowh, sz=24, hdr_fill=NAVY, hdr_c=WHITE, first_fill=None, alt=""):
    return dict(t="table", x=x, y=y, colw=colw, rows=rows, rowh=rowh, sz=sz, hdr_fill=hdr_fill, hdr_c=hdr_c,
                first_fill=first_fill, alt=alt, anim=None)


# glyphs (all native shapes) ----------------------------------------------
def check(cx, cy, s, color, lw=3.0, alt="Tick mark"):
    return poly([(cx - .45 * s, cy + .02 * s), (cx - .12 * s, cy + .36 * s), (cx + .5 * s, cy - .38 * s)],
                line=color, lw=lw, closed=False, alt=alt)


def cross(cx, cy, s, color, lw=3.0):
    return [line(cx - .38 * s, cy - .38 * s, cx + .38 * s, cy + .38 * s, color, lw, alt="Cross mark"),
            line(cx - .38 * s, cy + .38 * s, cx + .38 * s, cy - .38 * s, color, lw, alt="Cross mark")]


def pin(cx, cy, r, fill, hole=OFF, alt="Location pin"):
    pts = []
    for k in range(25):
        th = math.radians(-30 + 240 * k / 24)
        pts.append((cx + r * math.cos(th), cy - r * math.sin(th)))
    pts.append((cx, cy + 2.1 * r))
    return [poly(pts, fill=fill, alt=alt), ell(cx - .38 * r, cy - .38 * r, .76 * r, .76 * r, fill=hole, alt="Pin centre")]


def disc_icon(cx, cy, d, glyph, fill=TEAL, fg=WHITE):
    """Round badge with a simple white glyph. glyph: home|map|call|report|guide|lock|eye|check|pencil"""
    r = d / 2
    els = [ell(cx - r, cy - r, d, d, fill=fill, alt="Icon badge")]
    s = d
    if glyph == "home":
        els += [poly([(cx - .30 * s, cy - .02 * s), (cx, cy - .30 * s), (cx + .30 * s, cy - .02 * s)], fill=fg, alt="Roof"),
                rect(cx - .20 * s, cy - .02 * s, .40 * s, .30 * s, fill=fg, alt="House body")]
    elif glyph == "map":
        els += pin(cx, cy - .08 * s, .17 * s, fg, hole=fill)
    elif glyph == "call":
        els += [rect(cx - .15 * s, cy - .28 * s, .30 * s, .56 * s, fill=fg, r=.05 * s, alt="Phone body"),
                ell(cx - .04 * s, cy + .14 * s, .08 * s, .08 * s, fill=fill, alt="Phone button")]
    elif glyph == "report":
        els += [rect(cx - .27 * s, cy - .16 * s, .54 * s, .36 * s, fill=fg, r=.05 * s, alt="Camera body"),
                ell(cx - .11 * s, cy - .09 * s, .22 * s, .22 * s, fill=fill, alt="Camera lens")]
    elif glyph == "guide":
        els += [poly([(cx - .28 * s, cy - .18 * s), (cx - .02 * s, cy - .10 * s), (cx - .02 * s, cy + .24 * s), (cx - .28 * s, cy + .16 * s)], fill=fg, alt="Book left page"),
                poly([(cx + .28 * s, cy - .18 * s), (cx + .02 * s, cy - .10 * s), (cx + .02 * s, cy + .24 * s), (cx + .28 * s, cy + .16 * s)], fill=fg, alt="Book right page")]
    elif glyph == "lock":
        els += [rect(cx - .20 * s, cy - .02 * s, .40 * s, .30 * s, fill=fg, r=.04 * s, alt="Lock body"),
                poly([(cx - .12 * s, cy - .02 * s), (cx - .12 * s, cy - .18 * s), (cx, cy - .28 * s), (cx + .12 * s, cy - .18 * s), (cx + .12 * s, cy - .02 * s)], line=fg, lw=3, closed=False, alt="Lock shackle")]
    elif glyph == "eye":
        els += [ell(cx - .30 * s, cy - .16 * s, .60 * s, .32 * s, fill=fg, alt="Eye"),
                ell(cx - .09 * s, cy - .09 * s, .18 * s, .18 * s, fill=fill, alt="Pupil")]
    elif glyph == "check":
        els += [check(cx, cy, .9 * s, fg, lw=3.5)]
    elif glyph == "pencil":
        els += [poly([(cx - .26 * s, cy + .26 * s), (cx - .22 * s, cy + .08 * s), (cx + .14 * s, cy - .28 * s), (cx + .28 * s, cy - .14 * s), (cx - .08 * s, cy + .22 * s)], fill=fg, alt="Pencil")]
    return els


# decorative art ----------------------------------------------------------
def wave_pts(y0, amp, lam, ph, step=0.1):
    n = int(W / step) + 1
    return [(i * step, y0 - amp * math.sin(2 * math.pi * i * step / lam + ph)) for i in range(n)]


def waves(level, dark=False):
    """Water band on the bottom edge. level 0..1; higher level = taller band."""
    hgt = (0.30 if dark else 0.14) + 0.50 * level
    top = H - hgt
    amp = 0.03 + 0.05 * level
    a, b = (("0B5F6B", TEAL) if dark else (WAVE_BAND_A, WAVE_BAND_B))
    back = wave_pts(top - 0.07, amp, 3.1, 1.0)
    front = wave_pts(top, amp, 2.4, 0.0)
    ln = TEAL_L if dark else TEAL
    return [
        poly(back + [(W, H), (0, H)], fill=a, alt="Decorative water layer, back"),
        poly(front + [(W, H), (0, H)], fill=b, alt="Decorative water layer, front"),
        poly(front, line=ln, lw=1.75, closed=False, alt="Decorative wave line"),
        poly(wave_pts(top + 0.16 + 0.1 * level, amp * .8, 1.9, 2.2), line=ln, lw=1.0, closed=False, alt="Decorative wave line, lower"),
    ]


def gauge(level, dark=False):
    """Thin water-level scale on the right edge; the fill height is the deck's storyline."""
    x, y0, y1 = 12.92, 1.35, 6.45
    h = (y1 - y0)
    fh = max(0.05, h * level)
    tr = "1C3A62" if dark else TRACK
    els = [rect(x, y0, .12, h, fill=tr, r=.06, alt="Water-level scale, empty track"),
           rect(x, y1 - fh, .12, fh, fill=TEAL if not dark else TEAL_L, r=.06, alt="Water-level scale, filled to the current level")]
    for k in range(5):
        yy = y1 - h * k / 4
        els.append(line(x - .12, yy, x - .02, yy, MUTED if not dark else "5E7BA0", 1, alt="Scale tick"))
    els.append(ell(x - .05, y1 - fh - .11, .22, .22, fill=TEAL, line=WHITE if not dark else NAVY, lw=1.5, alt="Water-level marker"))
    return els


def stepped(cx, tiers, ground=H, color=NAVY_FRONT, alt=""):
    """tiers: [(half_width, height_above_ground)] narrowing upward -> one polygon."""
    pts = [(cx - tiers[0][0], ground)]
    prev = ground
    for hw, ht in tiers:
        y = ground - ht
        pts += [(cx - hw, prev), (cx - hw, y)]
        prev = y
    rpts = []
    prev = ground
    for hw, ht in tiers:
        y = ground - ht
        rpts += [(cx + hw, prev), (cx + hw, y)]
        prev = y
    pts += list(reversed(rpts))
    pts.append((cx + tiers[0][0], ground))
    return poly(pts, fill=color, alt=alt)


def skyline(tower_x=11.6, spire_x=8.0, seed=11):
    rng = random.Random(seed)
    els = []
    x = -0.1
    while x < W:  # back layer, lighter
        w = rng.uniform(.55, 1.05)
        hgt = rng.uniform(.9, 2.1)
        els.append(rect(x, H - hgt, w, hgt, fill=NAVY_BACK, alt="Decorative skyline, back layer"))
        if rng.random() < .5:
            els.append(rect(x + w * .3, H - hgt - .22, w * .4, .22, fill=NAVY_BACK, alt="Decorative rooftop block"))
        x += w + rng.uniform(.0, .12)
    x = 0.2
    while x < W:  # front layer, darker
        w = rng.uniform(.6, 1.2)
        hgt = rng.uniform(.55, 1.5)
        if abs(x + w / 2 - tower_x) > 1.0 and abs(x + w / 2 - spire_x) > .85:
            els.append(rect(x, H - hgt, w, hgt, fill=NAVY_FRONT, alt="Decorative skyline, front layer"))
            if rng.random() < .4:
                els.append(line(x + w / 2, H - hgt, x + w / 2, H - hgt - .35, NAVY_FRONT, 1.75, alt="Decorative antenna"))
        x += w + rng.uniform(.04, .2)
    els.append(stepped(tower_x, [(.50, 2.3), (.40, 2.95), (.31, 3.3), (.22, 3.6), (.13, 3.85), (.03, 4.5)],
                       alt="Decorative Baiyoke-style tower silhouette"))
    els.append(stepped(spire_x, [(.58, .45), (.45, .85), (.34, 1.2), (.26, 1.5), (.18, 1.78), (.1, 2.0), (.03, 2.5)],
                       alt="Decorative temple spire silhouette"))
    return els


def grid(color=GRID_DARK, y_to=5.2):
    els = []
    for i in range(1, 14):
        els.append(line(i, 0, i, y_to, color, .75, alt="Decorative map grid line"))
    for j in range(1, int(y_to) + 1):
        els.append(line(0, j, W, j, color, .75, alt="Decorative map grid line"))
    return els


def circuit(color=TEAL_L):
    pts = [(5.4, 0.75), (6.9, 0.75), (7.3, 0.35), (9.2, 0.35), (9.6, 0.75), (11.2, 0.75), (11.6, 0.45), (12.5, 0.45)]
    els = [poly(pts, line=color, lw=1.5, closed=False, alt="Decorative circuit trace")]
    for px, py in [pts[1], pts[2], pts[3], pts[4], pts[5], pts[6]]:
        els.append(ell(px - .07, py - .07, .14, .14, fill=NAVY, line=color, lw=1.5, alt="Decorative sensor node"))
    els += pin(12.9, 0.38, .14, color, hole=NAVY)
    return els


def lotus(cx, by, s, color):
    """Five-petal lotus outline, flat line art."""
    els = []
    base = [(0, -1), (.2, -.62), (.22, -.25), (0, 0), (-.22, -.25), (-.2, -.62)]
    for ang in (-60, -30, 0, 30, 60):
        a = math.radians(ang)
        pts = [(cx + s * (px * math.cos(a) - py * math.sin(a)), by + s * (px * math.sin(a) + py * math.cos(a))) for px, py in base]
        els.append(poly(pts, line=color, lw=1.25, alt="Decorative lotus petal outline"))
    return els


# slide chrome ------------------------------------------------------------
def light_slide(n, title, level):
    s = dict(bg=OFF, dark=False, els=[], notes="", trans="fade", n=n, title=title)
    s["els"] += waves(level) + gauge(level)
    s["els"].append(rect(.7, .52, .08, .56, fill=TEAL, alt="Title accent bar"))
    s["els"].append(text(.95, .42, 11.7, .75, title, sz=34, b=True, c=INK, anchor="ctr"))
    s["els"].append(dict(t="num", x=12.0, y=7.0, w=.9, h=.38, sz=16, c=INK, on=WAVE_BAND_B))
    return s


def dark_slide(n, level):
    s = dict(bg=NAVY, dark=True, els=[], notes="", trans="fade", n=n, title="")
    s["els"] += grid() + circuit() + skyline() + waves(level, dark=True)
    s["els"].append(dict(t="num", x=12.0, y=7.0, w=.9, h=.38, sz=16, c=WHITE, on="0E7C86"))
    return s


def A(fx, mode="after"):
    return (fx, mode)


# slides ------------------------------------------------------------------
def build():
    S = []

    # 1 Title ---------------------------------------------------------------
    s = dark_slide(1, .45)
    s["trans"] = "fade"
    s["els"] += lotus(1.2, 1.15, .62, TEAL_L)
    s["els"] += [
        text(.9, 1.35, 11.0, 1.1, "Disaster Alert & Rescue", sz=60, b=True, c=WHITE, on=NAVY, anchor="ctr", anim=A("fade")),
        text(.9, 2.65, 8.2, 1.35, "A Thai-first flood warning app that works offline and never says ‘Safe’ when it does not know.",
             sz=28, c=WHITE, on=NAVY, anim=A("fade")),
        text(.9, 4.2, 8.2, .5, "Flutter app · Python backend · ESP32 sensors", sz=24, c=TEAL_L, on=NAVY, anim=A("fade")),
        text(.9, 4.75, 4.0, .45, "2026-11-23", sz=24, c=WHITE, on=NAVY, anim=A("fade")),
    ]
    s["notes"] = 'Our goal is simple: warn people in Thailand about floods faster than the slow channels do, and keep working even when the signal is gone.'
    S.append(s)

    # 2 Problem -------------------------------------------------------------
    s = light_slide(2, "The problem", .12)
    cols = [
        ("clock", "Warnings arrive late, often on screens nobody is watching"),
        ("signal", "People in a flood are scared, one-handed, low battery, weak or no signal"),
        ("pin", "Goal: tell a person about a warning for **their location** faster than they would otherwise hear it"),
    ]
    for i, (g, t) in enumerate(cols):
        x = .7 + i * 4.0
        kids = [rect(x, 1.5, 3.75, 4.95, fill=CARD, line=BORDER, lw=1, r=.12, alt="Card background")]
        cx, cy = x + 1.875, 2.45
        if g == "clock":
            kids += [ell(cx - .6, cy - .6, 1.2, 1.2, fill=OFF, line=INK, lw=3, alt="Clock face"),
                     line(cx, cy, cx, cy - .38, INK, 3, alt="Clock minute hand"), line(cx, cy, cx + .27, cy + .1, INK, 3, alt="Clock hour hand")]
        elif g == "signal":
            kids += [rect(cx - .36, cy - .65, .72, 1.3, fill=OFF, line=INK, lw=3, r=.1, alt="Phone outline")]
            for k in range(4):
                bh = .14 + .12 * k
                kids.append(rect(cx - .27 + k * .14, cy + .3 - bh, .1, bh, fill=INK if k == 0 else TRACK, line=INK, lw=1, alt="Signal bar" + (" (one bar only)" if k == 0 else " (empty)")))
        else:
            kids += pin(cx, cy - .12, .42, TEAL_D, hole=CARD)
        kids.append(text(x + .3, 3.5, 3.15, 2.85, t, sz=28, c=INK, on=CARD, lh=1.15))
        s["els"].append(group(kids, alt="Problem card " + str(i + 1), anim=A("fade")))
    s["notes"] = 'Official warnings often arrive late, on screens nobody is watching. And in a flood, people are frightened, holding a phone in one hand, low on battery, with weak or no signal. So the test we set ourselves is this: a frightened person finds the alert level and the SOS button in under two seconds, with no signal.'
    S.append(s)

    # 3 What the app does ---------------------------------------------------
    s = light_slide(3, "What the app does", .22)
    rows = [
        ("home", "Home", "Alert band for your area, place in words, hold-to-SOS, nearest shelter, area-tagged notices"),
        ("map", "Map", "Offline Bangkok map, about 110 shelters, community-sensor markers"),
        ("call", "Call", "One-tap emergency lines; you always press the final call or send"),
        ("report", "Report", "Photo, location, note; saved on the phone only, and says so first"),
        ("guide", "Guide", "Offline first-aid and evacuation topics, in wording we have approved"),
    ]
    for i, (g, name, d) in enumerate(rows):
        y = 1.45 + i * 1.04
        kids = [rect(.7, y, 11.95, .94, fill=CARD, line=BORDER, lw=1, r=.12, alt="Card background")]
        kids += disc_icon(1.3, y + .47, .64, g)
        kids += [text(1.85, y, 1.6, .94, name, sz=28, b=True, c=INK, on=CARD, anchor="ctr"),
                 text(3.5, y, 8.95, .94, d, sz=24, c=INK, on=CARD, anchor="ctr", lh=1.12)]
        s["els"].append(group(kids, alt="Feature row: " + name, anim=A("wipe")))
    s["notes"] = 'Five screens. Home shows the alert for where you are, with a hold-to-SOS button and the nearest shelter. Map works offline, with about 110 Bangkok shelters. Call gives one-tap emergency lines, and you always press the final call or send yourself. Report saves a photo, location and note on the phone only, and says so before saving. Guide holds offline first-aid and evacuation topics in approved wording. The app is Thai by default with an English switch, has day and night themes, and works at 1.5 times text size.'
    S.append(s)

    # 4 Tiers ---------------------------------------------------------------
    s = light_slide(4, "Every state is icon + word + colour", .32)
    tiers = [("Safe", SAFE, INK, "ok"), ("Watch", WATCH, INK, "half"), ("Warning", WARN, INK, "tri"), ("Danger", DANGER, WHITE, "x")]
    for i, (word, col, fg, g) in enumerate(tiers):
        x = .7 + i * 3.0
        kids = [rect(x, 1.45, 2.85, 2.35, fill=col, r=.14, alt=word + " tile background")]
        cx, cy = x + 1.425, 2.3
        kids.append(ell(cx - .45, cy - .45, .9, .9, fill=WHITE, alt="Icon disc"))
        if g == "ok":
            kids.append(check(cx, cy, .8, INK, lw=5))
        elif g == "half":
            kids += [ell(cx - .28, cy - .28, .56, .56, fill=WHITE, line=INK, lw=3.5, alt="Watch icon ring"),
                     poly([(cx, cy - .28), (cx + .28, cy - .28 + .0), (cx + .28, cy), (cx + .22, cy + .17), (cx + .1, cy + .26), (cx, cy + .28)], fill=INK, alt="Watch icon, half filled")]
        elif g == "tri":
            kids += [poly([(cx, cy - .3), (cx + .33, cy + .26), (cx - .33, cy + .26)], fill=INK, alt="Warning triangle"),
                     line(cx, cy - .08, cx, cy + .08, WHITE, 3.5, alt="Exclamation stem"), ell(cx - .03, cy + .13, .06, .06, fill=WHITE, alt="Exclamation dot")]
        else:
            kids += cross(cx, cy, .8, INK, lw=5)
        kids.append(text(x, 3.05, 2.85, .65, word, sz=32, b=True, c=fg, on=col, al="c", anchor="ctr"))
        s["els"].append(group(kids, alt="Alert tier: " + word, anim=A("fade")))
    bl = ["Never colour alone", "Tap targets at least 48 dp, text at least 16 sp", "Offline is a normal state, never red",
          "Stale, offline, faulty or missing data is **“no data”**, never Safe"]
    for i, t in enumerate(bl):
        y = 4.2 + i * .56
        s["els"].append(ell(.78, y + .17, .2, .2, fill=TEAL_D, alt="Bullet marker"))
        s["els"].append(text(1.15, y, 11.4, .5, t, sz=24, c=INK, anchor="ctr"))
    s["notes"] = 'Every state is an icon, a word and a colour, never colour alone. That matters for colour-blind users, for glare, and for night use. The most important state is “no data”: if data is old, offline, faulty or missing, we say so. We never show Safe when we do not know.'
    S.append(s)

    # 5 How it works --------------------------------------------------------
    s = light_slide(5, "How it works", .45)
    s["trans"] = "push"
    s["els"].append(group([
        rect(9.9, 1.45, 2.65, 2.85, fill=CARD, line=INK, lw=3, r=.25, alt="Phone outline"),
        text(9.9, 1.7, 2.65, .5, "Phone app", sz=28, b=True, c=INK, on=CARD, al="c", anchor="ctr"),
        text(10.05, 2.35, 2.35, 1.7, "Caches every snapshot and shows how old it is", sz=24, c=INK, on=CARD, al="c", lh=1.12),
    ], alt="Phone app node", anim=A("fade")))

    def node(x, y, w, label, fill=CARD):
        return [rect(x, y, w, 1.05, fill=fill, line=TEAL_D, lw=2.5, r=.12, alt="Node box"),
                text(x, y, w, 1.05, label, sz=24, b=True, c=INK, on=fill, al="c", anchor="ctr", lh=1.1)]
    lane1 = node(.7, 1.45, 2.2, "ESP32 sensors") + [
        line(2.9, 1.975, 5.0, 1.975, TEAL_D, 3, arrow=True, alt="Arrow: signed POST"),
        text(2.9, 1.4, 2.1, .5, "signed POST", sz=24, c=MUTED, on=OFF, al="c", anchor="ctr")] +         node(5.0, 1.45, 2.2, "Python backend") + [
        line(7.2, 1.975, 9.9, 1.975, TEAL_D, 3, arrow=True, alt="Arrow: HTTPS JSON"),
        text(7.2, 1.4, 2.7, .5, "HTTPS JSON", sz=24, c=MUTED, on=OFF, al="c", anchor="ctr")]
    lane2 = node(.7, 3.25, 2.2, "TMD official CAP feed") + [
        line(2.9, 3.775, 5.0, 3.775, TEAL_D, 3, arrow=True, alt="Arrow: feed to poller")] +         node(5.0, 3.25, 2.2, "Poller") + [
        line(7.2, 3.775, 9.9, 3.775, TEAL_D, 3, arrow=True, alt="Arrow: alerts snapshot"),
        text(7.2, 3.2, 2.7, .5, "alerts snapshot", sz=24, c=MUTED, on=OFF, al="c", anchor="ctr")]
    s["els"].append(group(lane1, alt="Lane 1: sensor readings to phone", anim=A("wipe")))
    s["els"].append(group(lane2, alt="Lane 2: official alerts to phone", anim=A("wipe")))
    bl = ["Backend: Python standard library only, SQLite, one process",
          "The phone caches every snapshot and shows how old it is",
          "If the poller dies, the snapshot’s own timestamp ages and the app says **“may be out of date”**"]
    ys = [4.7, 5.3, 5.9]
    hs = [.5, .5, .95]
    for t, y, h in zip(bl, ys, hs):
        s["els"].append(ell(.78, y + .17, .2, .2, fill=TEAL_D, alt="Bullet marker"))
        s["els"].append(text(1.15, y, 11.4, h, t, sz=24, c=INK, lh=1.12))
    s["notes"] = 'Two paths end at the phone. Sensors send signed readings to a small Python backend. Separately, we read the official TMD alert feed and publish an alerts snapshot. The phone keeps every snapshot and shows how old it is. The app ages data from the data’s own timestamp, not from when it was downloaded, so a dead poller cannot look fresh. Each sensor signs its readings with its own key, the server re-checks range, jumps and stuck values, and a silent or faulty sensor becomes “unknown”.'
    S.append(s)

    # 6 Rules ---------------------------------------------------------------
    s = light_slide(6, "Rules that never bend", .55)
    cards = [
        ("check", "Never a false Safe", "Only an official alert can raise a level"),
        ("eye", "Observations, not orders", "Sensors say “community sensor, not an official gauge”. No official warnings or evacuation orders."),
        ("pencil", "Approved words only", "Safety text is never reworded; new text is marked DRAFT until approved"),
        ("lock", "Privacy", "Keys stay on the server; GPS stays on the phone unless approved"),
    ]
    for i, (g, h1, body) in enumerate(cards):
        x = .7 + (i % 2) * 6.05
        y = 1.4 + (i // 2) * 2.65
        s["els"].append(rect(x, y, 5.9, 2.5, fill=CARD, line=BORDER, lw=1, r=.12, alt="Card background"))
        s["els"].append(text(x + 1.15, y + .1, 4.55, .9, h1, sz=28, b=True, c=INK, on=CARD, anchor="ctr", lh=1.05))
        s["els"].append(text(x + .3, y + 1.1, 5.3, 1.3, body, sz=24, c=INK, on=CARD, lh=1.12))
    for i, (g, h1, body) in enumerate(cards):  # icon badges animate in; the rule text stays on screen
        x = .7 + (i % 2) * 6.05
        y = 1.4 + (i // 2) * 2.65
        s["els"].append(group(disc_icon(x + .62, y + .55, .72, g), alt="Badge for rule: " + h1, anim=A("fade")))
    s["notes"] = 'Four rules we never break. Only an official alert can raise a level. Sensors are labelled observations, not official gauges, and the app never issues warnings or evacuation orders. Safety wording is never rewritten, and anything new is marked DRAFT until approved. Keys stay on the server, and GPS stays on the phone unless we are cleared to send it. We also avoid any government look or name, and add no new packages or services without a yes. Sensors will not raise area alerts until we have a season of comparison data.'
    S.append(s)

    # 7 Where we are --------------------------------------------------------
    s = light_slide(7, "Where we are", .65)
    s["trans"] = "push"
    s["els"].append(text(.7, 1.4, 5.8, .6, "Done and tested", sz=28, b=True, c=TEAL_D, anchor="ctr"))
    s["els"].append(text(6.95, 1.4, 5.6, .6, "Not done", sz=28, b=True, c=INK, anchor="ctr"))
    s["els"].append(line(6.7, 1.45, 6.7, 6.4, BORDER, 1.5, alt="Column divider"))
    done = [("App with 5 tabs, 4 tiers, SOS, offline map", .78), ("Sensor backend, signed readings", .45),
            ("Official TMD alerts end to end", .45), ("Province targeting, alert detail, history", .78),
            ("“Posted notice” redesign; stale-data and clock-change fixes", .78)]
    y = 2.1
    for t, h in done:
        kids = [ell(.7, y + .03, .42, .42, fill=SAFE, alt="Done marker"), check(.91, y + .24, .28, INK, lw=2.5),
                text(1.3, y, 5.2, h, t, sz=24, c=INK, lh=1.12)]
        s["els"].append(group(kids, alt="Done item", anim=A("wipe")))
        y += h + .12
    notdone = [("Backend not on HTTPS, so nobody can be warned yet", .78), ("No push notification", .45),
               ("No location request at app open", .78), ("Sensors never run on real hardware", .78),
               ("Guide has no expert sign-off; 191/199/1155 unconfirmed", .78)]
    y = 2.1
    for t, h in notdone:
        s["els"].append(ell(6.97, y + .03, .42, .42, fill=OFF, line=INK, lw=2.5, alt="Open circle: not done"))
        s["els"].append(text(7.6, y, 5.1, h, t, sz=24, c=INK, lh=1.12))
        y += h + .12
    s["notes"] = 'The right-hand column is the real story. The app and the server are built and tested, but the backend is not on HTTPS, so nobody can be warned yet. There is no push notification, no location request when the app opens, the sensors have never run on real hardware, the Guide has no expert sign-off, and the numbers 191, 199 and 1155 are still unconfirmed.'
    S.append(s)

    # 8 Proof ---------------------------------------------------------------
    s = light_slide(8, "Proof, honestly", .75)
    for i, (num, cap) in enumerate([("599", "Flutter tests (CI set)"), ("134", "Backend tests")]):
        x = .7 + i * 6.05
        s["els"].append(group([
            rect(x, 1.4, 5.9, 2.15, fill=CARD, line=BORDER, lw=1, r=.12, alt="Card background"),
            text(x, 1.4, 5.9, 1.4, num, sz=88, b=True, c=TEAL_D, on=CARD, al="c", anchor="ctr", lh=1.0),
            text(x, 2.85, 5.9, .55, cap, sz=28, c=INK, on=CARD, al="c", anchor="ctr")], alt="Stat card " + num, anim=A("fade")))
    items = [
        ("ok", "Re-run 2026-11-23: both suites pass; flutter analyze clean", .5),
        ("tri", "**Not proof:** screenshots, firmware, a real phone, a live TMD run behind HTTPS", .85),
        ("dia", "Simulated audit of 100 Bangkok residents: **35/100, blocked** (code-based reasoning, not user research)", .85),
    ]
    y = 3.8
    for g, t, h in items:
        if g == "ok":
            s["els"] += [ell(.78, y + .08, .36, .36, fill=SAFE, alt="Pass marker"), check(.96, y + .26, .24, INK, lw=2.5)]
        elif g == "tri":
            s["els"] += [poly([(.96, y + .06), (1.16, y + .44), (.76, y + .44)], fill=WARN, alt="Caution marker"),
                         line(.96, y + .2, .96, y + .31, INK, 2.5, alt="Exclamation stem")]
        else:
            s["els"].append(poly([(.96, y + .06), (1.16, y + .25), (.96, y + .44), (.76, y + .25)], fill=WATCH, alt="Simulation marker"))
        s["els"].append(text(1.4, y, 11.2, h, t, sz=24, c=INK, lh=1.12))
        y += h + .17
    s["notes"] = '599 Flutter tests and 134 backend tests, re-run on 2026-11-23. Both pass and the analyzer is clean. But that is not proof the product works: screenshots, firmware, a real phone and a live TMD run behind HTTPS are all still missing. We also ran a simulated audit of 100 Bangkok residents. It scored 35 out of 100, blocked. That is a simulation reasoned from the code, not user research, and a real five-person phone session is still to do. The main reason for the low score: there is no warning path in a release build.'
    S.append(s)

    # 9 Needs ---------------------------------------------------------------
    s = light_slide(9, "What we need to unblock", 1.0)
    rows = [
        ["Backend host, route, budget (Cloudflare chosen)", "Any real use"],
        ["Confirm 191, 199, 1155", "Release"],
        ["Two expert reviewers for the Guide (medical, disaster management)", "Release"],
        ["App name, data controller, privacy notice", "Store release"],
        ["Yes to ask for location at launch", "Nearest shelter on first open"],
        ["SOS order, Danger advice line, shelter data, week-indoors guide", "Panic-readiness tasks"],
        ["Decide how to handle address lookup (GPS goes to OpenStreetMap)", "Privacy notice"],
    ]
    s["els"].append(table(.7, 1.3, [7.45, 4.5], [["Input", "Unblocks"]] + rows, [.5, .78, .45, .78, .45, .45, .78, .78],
                          sz=24, first_fill="CFE8E6", alt="Table: what we need to unblock the project and what each input enables"))
    s["els"].append(group([rect(8.5, .5, 4.05, .5, fill="CFE8E6", r=.25, alt="Tag background"),
                           text(8.5, .5, 4.05, .5, "Blocks everything else", sz=18, b=True, c=INK, on="CFE8E6", al="c", anchor="ctr")],
                          alt="Tag: first row blocks everything else", anim=A("fade")))
    s["notes"] = 'The first row blocks everything else: without a backend host, route and budget, nothing can be used for real. Cloudflare is chosen, but the route is undecided. After that: confirm the three emergency numbers, get two expert reviewers for the Guide, settle the app name and privacy notice, agree to ask for location at launch, finalise the panic-readiness content, and decide how to handle address lookup, since GPS goes to OpenStreetMap. Fourteen decisions are tracked; these seven are the headline ones.'
    S.append(s)

    # 10 Next ---------------------------------------------------------------
    s = light_slide(10, "What comes next", .8)
    s["trans"] = "push"
    steps = [
        ("1", "Hosting and delivery", "HTTPS, kill switch, live TMD run, latency table, then push", .85),
        ("2", "Panic-readiness", "Location at launch, per-area level, SOS order, shelter status", .85),
        ("3", "Trust", "Verified numbers, expert sign-off, privacy notice", .85),
        ("4", "Sensors in the field", "Hardware, a season beside an official gauge", .85),
        ("5", "Reach", "More languages, store release", .85),
    ]
    s["els"].append(line(1.1, 1.9, 1.1, 5.3, TEAL_D, 3, alt="Track line"))
    for i, (ltr, h1, d, h) in enumerate(steps):
        y = 1.4 + i * .95
        first = i == 0
        kids = [rect(.7, y, 11.95, h, fill="CFE8E6" if first else CARD, line=TEAL_D if first else BORDER, lw=2.5 if first else 1, r=.12, alt="Step card"),
                ell(.8, y + .14, .6, .6, fill=TEAL_D if first else TEAL, alt="Step node"),
                text(.8, y + .14, .6, .6, ltr, sz=28, b=True, c=WHITE, on=TEAL_D, al="c", anchor="ctr", lh=1.0),
                text(1.65, y, 3.35, h, h1, sz=28, b=True, c=INK, on=CARD, anchor="ctr", lh=1.05),
                text(5.1, y, 5.0 if first else 7.4, h, d, sz=24, c=INK, on=CARD, anchor="ctr", lh=1.1)]
        if first:
            kids += [rect(10.35, y + .18, 2.05, .52, fill=TEAL_D, r=.26, alt="First-step tag"),
                     text(10.35, y + .18, 2.05, .52, "FIRST", sz=20, b=True, c=WHITE, on=TEAL_D, al="c", anchor="ctr")]
        s["els"].append(group(kids, alt="Step " + ltr, anim=A("wipe")))
    s["els"].append(text(.7, 6.2, 11.9, .42, "Other hazards are out of scope by decision.", sz=20, c=MUTED, on=OFF, anchor="ctr"))
    s["notes"] = 'Hosting comes first, because without a deployed HTTPS backend nobody is warned. Only then can we measure the delay from “feed sent” to “shown on phone”. After that: panic-readiness, trust, sensors in the field, and reach. Other hazards are out of scope by decision; floods are the focus.'
    S.append(s)

    # 11 Future -------------------------------------------------------------
    s = light_slide(11, "Future development (what we want to add)", .6)
    groups = [
        ("Warn sooner", ["Push notifications by province", "Location at launch, shown with its age", "\u201cHome level near you\u201d rule"]),
        ("Help in the moment", ["SOS with a chosen kind of emergency", "Report labels: trapped, medicine, evacuation", "Week-indoors guide and family \u201cI am OK\u201d message"]),
        ("Know more", ["Real road-flood map, not today\u2019s demo layer", "Shelter details: open or full, pets, ramp, phone"]),
        ("Reach more people", ["Burmese, Lao and Khmer interface"]),
    ]
    y = 1.35
    for gname, items in groups:
        ih = .42
        gh = max(len(items) * ih + .06 * (len(items) - 1) + .24, 1.0)
        kids = [rect(.7, y, 11.95, gh, fill=CARD, line=BORDER, lw=1, r=.1, alt="Group card background"),
                text(.9, y, 2.75, gh, gname, sz=28, b=True, c=TEAL_D, on=CARD, anchor="ctr", lh=1.05)]
        iy = y + (gh - (len(items) * ih + .06 * (len(items) - 1))) / 2
        for t in items:
            kids.append(ell(3.85, iy + (ih - .22) / 2, .22, .22, fill=CARD, line=INK, lw=2, alt="Open circle: not built yet"))
            kids.append(text(4.25, iy, 8.2, ih, t, sz=24, c=INK, on=CARD, anchor="ctr", lh=1.0))
            iy += ih + .06
        s["els"].append(group(kids, alt="Future group: " + gname, anim=A("fade")))
        y += gh + .12
    s["notes"] = 'The first item is the biggest gap and the real answer to our core problem: a warning app that has to be open is weak. One item is already built: the SOS sheet now opens at once and fills in the address later. Everything else on this slide still needs a decision or approved wording before it is built, and nothing here is promised. Today’s road-flood colours are only a demo with random data and draft wording; there is no real per-road data source yet, so please never read them as live flooding. Shelter data today: 111 shelters in the list, only 19 with a phone number, none with an open or full status. Other hazards stay out of scope.'
    S.append(s)

    # 12 How we build -------------------------------------------------------
    s = light_slide(12, "How we build", .45)
    bl = [("Test first, then code, then an independent review; safety-critical code gets the closest look", 1.7),
          ("Small commits; nothing is committed or pushed without an explicit go-ahead", 1.3),
          ("Work stays inside the roadmap; a new idea needs a yes before any code", 1.3)]
    y = 1.5
    for i, (t, h) in enumerate(bl):
        s["els"].append(ell(.7, y + .02, .5, .5, fill=TEAL_D, alt="Number badge"))
        s["els"].append(text(.7, y + .02, .5, .5, str(i + 1), sz=24, b=True, c=WHITE, on=TEAL_D, al="c", anchor="ctr", lh=1.0))
        s["els"].append(text(1.45, y, 6.4, h, t, sz=24, c=INK, lh=1.15))
        y += h + .3
    # three-step loop
    pts = {"Test": (10.4, 2.4), "Code": (11.75, 4.85), "Review": (9.05, 4.85)}
    loop = []
    order = ["Test", "Code", "Review"]
    for a, b in zip(order, order[1:] + order[:1]):
        (x1, y1), (x2, y2) = pts[a], pts[b]
        dx, dy = x2 - x1, y2 - y1
        d = math.hypot(dx, dy)
        ux, uy = dx / d, dy / d
        loop.append(line(x1 + ux * .95, y1 + uy * .95, x2 - ux * .98, y2 - uy * .98, TEAL_D, 3, arrow=True, alt=f"Arrow: {a} to {b}"))
    for name, (cx, cy) in pts.items():
        loop += [ell(cx - .85, cy - .85, 1.7, 1.7, fill=CARD, line=TEAL_D, lw=3, alt=f"Loop step: {name}"),
                 text(cx - .85, cy - .85, 1.7, 1.7, name, sz=28, b=True, c=INK, on=CARD, al="c", anchor="ctr", lh=1.0)]
    s["els"].append(group(loop, alt="Loop: test, code, review", anim=A("wipe")))
    s["notes"] = 'A short word on how we work: test first, small steps, and a review before anything moves on. Nothing is committed or pushed without a go-ahead, and new ideas get a yes before we write code. This slide is optional; skip it for a non-technical audience.'
    S.append(s)

    # 13 Close --------------------------------------------------------------
    s = dark_slide(13, .25)
    s["els"] += lotus(1.2, 1.15, .62, TEAL_L)
    s["els"] += [
        text(.9, 1.45, 10.0, 1.9, "The app is built. The road to real users is not.", sz=48, b=True, c=WHITE, on=NAVY, lh=1.15, anim=A("fade")),
        text(.9, 3.6, 8.3, 1.3, "Next step: choose the hosting route, so a real warning can reach a real phone.", sz=28, c=TEAL_L, on=NAVY, anim=A("fade")),
        text(.9, 7.0, 10.6, .38, "Province boundaries: COD-AB (CC BY-IGO) · Official alerts: TMD CAP · Flood history: GISTDA", sz=14, c=WHITE, on="0E7C86", anchor="ctr"),
    ]
    s["notes"] = 'The app is built; the road to real users is not. The single next step is to choose the hosting route, so that a real warning can reach a real phone.'
    S.append(s)
    return S


def check_deck(S):
    """Hard checks: counts, contrast, alt text, animation limits."""
    problems = []
    for s in S:
        anims = [e for e in s["els"] if e.get("anim")]
        if len(anims) > 6:
            problems.append(f"slide {s['n']}: {len(anims)} animations")

        def walk(els):
            for e in els:
                if e["t"] == "text":
                    if e["sz"] < 24 and e["sz"] not in (14, 16, 18, 20):
                        problems.append(f"slide {s['n']}: odd size {e['sz']}")
                    c = contrast(e["c"], e.get("on", OFF))
                    if c < 4.5:
                        problems.append(f"slide {s['n']}: contrast {c:.2f} for {e['paras'][0][0][0][:30]}")
                elif e["t"] == "num":
                    if contrast(e["c"], e["on"]) < 4.5:
                        problems.append(f"slide {s['n']}: number contrast")
                elif e["t"] == "grp":
                    walk(e["kids"])
                elif not e.get("alt"):
                    problems.append(f"slide {s['n']}: missing alt on {e['t']}")
        walk(s["els"])
    return problems


if __name__ == "__main__":
    S = build()
    print(len(S), "slides")
    for p in check_deck(S):
        print("PROBLEM", p)
