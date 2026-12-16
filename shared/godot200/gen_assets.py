"""Procedural art + audio for godot-200 games. PIL + stdlib wave only."""
import math, os, random, struct, wave
from PIL import Image, ImageDraw, ImageFont, ImageFilter

FONT_BOLD_CANDIDATES = [
    "/home/hatch/workspace/ebooks/batch73/romantasy-01/OpenSans-ExtraBold.ttf",
    "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]
FONT_REG_CANDIDATES = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    "/System/Library/Fonts/Supplemental/Arial.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
]

def font(size, bold=True):
    for path in (FONT_BOLD_CANDIDATES if bold else FONT_REG_CANDIDATES):
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except OSError:
                continue
    return ImageFont.load_default(size=size)

def lerp_c(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

def gradient(w, h, top, bottom):
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=lerp_c(top, bottom, y / max(h - 1, 1)))
    return img

def glow(img, cx, cy, r, color, strength=90):
    ov = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for i in range(12, 0, -1):
        rr = r * i / 12
        d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=color + (int(strength / i),))
    img.paste(Image.alpha_composite(img.convert("RGBA"), ov).convert("RGB"), (0, 0))

def speckles(d, w, h, rng, n=90, color=(255, 255, 255)):
    for _ in range(n):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        r = rng.uniform(1, 3.2)
        a = rng.randint(40, 150)
        d.ellipse([x - r, y - r, x + r, y + r], fill=lerp_c(color, (0, 0, 0), 1 - a / 255))

def star_pts(cx, cy, r, rot=-math.pi / 2):
    pts = []
    for i in range(10):
        ang = rot + i * math.pi / 5
        rad = r if i % 2 == 0 else r * 0.46
        pts.append((cx + math.cos(ang) * rad, cy + math.sin(ang) * rad))
    return pts

def rrs(d, box, radius, **kw):
    r = max(0, min(int(radius), int((box[2]-box[0])/2)-1, int((box[3]-box[1])/2)-1))
    if r <= 0:
        d.rectangle(box, **kw)
    else:
        d.rounded_rectangle(box, r, **kw)

def motif(d, kind, cx, cy, s, accent, accent2):
    """Draw the game's emblem centered at cx,cy with half-size s."""
    import math as _m
    if kind == "lantern":
        d.rounded_rectangle([cx - s * .52, cy - s * .72, cx + s * .52, cy + s * .72], s * .3, fill=(255, 170, 60))
        d.rounded_rectangle([cx - s * .38, cy - s * .58, cx + s * .38, cy + s * .58], s * .24, fill=(255, 214, 110))
        d.ellipse([cx - s * .16, cy - s * .3, cx + s * .16, cy + s * .34], fill=(255, 244, 200))
        d.rectangle([cx - s * .3, cy - s * .92, cx + s * .3, cy - s * .7], fill=(90, 50, 30))
        d.rectangle([cx - s * .3, cy + s * .7, cx + s * .3, cy + s * .9], fill=(90, 50, 30))
        d.arc([cx - s * .22, cy - s * 1.25, cx + s * .22, cy - s * .82], 180, 360, fill=(200, 160, 90), width=max(3, int(s * .06)))
    elif kind == "gem":
        pts = [(cx - s * .8, cy - s * .35), (cx - s * .35, cy - s * .85), (cx + s * .35, cy - s * .85),
               (cx + s * .8, cy - s * .35), (cx, cy + s * .95)]
        d.polygon(pts, fill=accent)
        d.polygon([(cx - s * .8, cy - s * .35), (cx + s * .8, cy - s * .35), (cx, cy + s * .95)], fill=lerp_c(accent, (0, 0, 0), .18))
        d.polygon([(cx - s * .35, cy - s * .85), (cx + s * .35, cy - s * .85), (cx, cy - s * .35)], fill=lerp_c(accent, (255, 255, 255), .45))
        d.line([(cx - s * .8, cy - s * .35), (cx + s * .8, cy - s * .35)], fill=(255, 255, 255), width=max(2, int(s * .04)))
        for dx, dy in [(-.95, -.8), (.9, -.95), (.75, .55)]:
            d.polygon(star_pts(cx + dx * s, cy + dy * s, s * .16), fill=accent2)
    elif kind == "apple":
        d.ellipse([cx - s * .78, cy - s * .45, cx + s * .78, cy + s * .95], fill=(232, 52, 48))
        d.ellipse([cx - s * .55, cy - s * .28, cx - s * .12, cy + s * .3], fill=(255, 130, 110))
        d.line([(cx, cy - s * .5), (cx + s * .12, cy - s * .95)], fill=(110, 70, 35), width=max(4, int(s * .09)))
        d.ellipse([cx + s * .1, cy - s * 1.02, cx + s * .85, cy - s * .55], fill=(74, 190, 90))
    elif kind == "letters":
        tiles = [("A", accent, -0.62, -0.15, -8), ("B", accent2, 0.05, -0.55, 6), ("C", (255, 120, 140), 0.62, 0.05, -5)]
        for ch, col, dx, dy, _r in tiles:
            x, y, t = cx + dx * s, cy + dy * s, s * .62
            d.rounded_rectangle([x - t / 2, y - t / 2, x + t / 2, y + t / 2], t * .18, fill=col)
            f = font(int(t * .62))
            d.text((x, y), ch, font=f, fill=(20, 24, 48), anchor="mm")
    elif kind == "fish":
        d.ellipse([cx - s * .85, cy - s * .5, cx + s * .65, cy + s * .5], fill=accent)
        d.polygon([(cx + s * .5, cy), (cx + s * 1.05, cy - s * .55), (cx + s * 1.05, cy + s * .55)], fill=lerp_c(accent, (0, 0, 0), .15))
        d.ellipse([cx - s * .62, cy - s * .28, cx - s * .34, cy], fill=(255, 255, 255))
        d.ellipse([cx - s * .55, cy - s * .21, cx - s * .41, cy - s * .07], fill=(16, 30, 50))
        d.arc([cx - s * .3, cy - s * .55, cx + s * .35, cy + s * .55], 300, 60, fill=accent2, width=max(3, int(s * .07)))
        for dx, dy, r in [(-1.0, -0.85, .12), (-0.7, -1.05, .09), (0.55, -0.95, .1)]:
            d.ellipse([cx + dx * s - r * s, cy + dy * s - r * s, cx + dx * s + r * s, cy + dy * s + r * s],
                      outline=(200, 240, 255), width=max(2, int(s * .035)))
    elif kind == "cart":
        d.polygon([(cx - s * .85, cy - s * .35), (cx + s * .85, cy - s * .35), (cx + s * .6, cy + s * .45), (cx - s * .6, cy + s * .45)], fill=(150, 96, 52))
        d.rectangle([cx - s * .92, cy - s * .48, cx + s * .92, cy - s * .3], fill=(110, 68, 36))
        for dx, col in [(-.45, accent2), (0, accent), (.45, (255, 120, 180))]:
            d.polygon([(cx + dx * s, cy - s * 1.0), (cx + (dx + .22) * s, cy - s * .48), (cx + (dx - .22) * s, cy - s * .48)], fill=col)
        for dx in (-0.5, 0.5):
            d.ellipse([cx + dx * s - s * .22, cy + s * .45, cx + dx * s + s * .22, cy + s * .89], fill=(60, 60, 70))
            d.ellipse([cx + dx * s - s * .09, cy + s * .58, cx + dx * s + s * .09, cy + s * .76], fill=(190, 195, 205))
    elif kind == "pipes":
        wdt = max(6, int(s * .34))
        d.line([(cx - s, cy + s * .55), (cx - s * .1, cy + s * .55), (cx - s * .1, cy - s * .55), (cx + s * .95, cy - s * .55)],
               fill=(70, 150, 190), width=wdt, joint="curve")
        d.line([(cx - s, cy + s * .55), (cx - s * .1, cy + s * .55), (cx - s * .1, cy - s * .55), (cx + s * .95, cy - s * .55)],
               fill=accent, width=max(3, int(s * .16)), joint="curve")
        d.ellipse([cx + s * .55, cy - s * .95, cx + s * 1.05, cy - s * .45], outline=accent2, width=max(4, int(s * .08)))
        d.line([(cx + s * .8, cy - s * .95), (cx + s * .8, cy - s * .45)], fill=accent2, width=max(3, int(s * .06)))
        d.line([(cx + s * .55, cy - s * .7), (cx + s * 1.05, cy - s * .7)], fill=accent2, width=max(3, int(s * .06)))
        d.ellipse([cx - s * 1.12, cy + s * .38, cx - s * .82, cy + s * .72], fill=accent2)
    elif kind == "star":
        d.polygon(star_pts(cx, cy, s), fill=accent)
        d.polygon(star_pts(cx, cy, s * .62), fill=lerp_c(accent, (255, 255, 255), .35))
        d.ellipse([cx - s * .14, cy - s * .1, cx - s * .02, cy + s * .02], fill=(60, 44, 10))
        d.ellipse([cx + s * .04, cy - s * .1, cx + s * .16, cy + s * .02], fill=(60, 44, 10))
        d.arc([cx - s * .18, cy - s * .02, cx + s * .2, cy + s * .3], 20, 160, fill=(60, 44, 10), width=max(3, int(s * .05)))
        for dx, dy, r in [(-1.05, -.75, .2), (1.0, -.9, .16), (.95, .7, .14)]:
            d.polygon(star_pts(cx + dx * s, cy + dy * s, r * s), fill=accent2)
    elif kind == "cupcake":
        d.polygon([(cx - s * .62, cy + s * .05), (cx + s * .62, cy + s * .05), (cx + s * .42, cy + s * .95), (cx - s * .42, cy + s * .95)], fill=(196, 120, 70))
        for i in range(-2, 3):
            d.line([(cx + i * s * .24, cy + s * .1), (cx + i * s * .17, cy + s * .9)], fill=(150, 84, 44), width=max(3, int(s * .05)))
        for dx, dy, r in [(-.45, -.05, .42), (.45, -.05, .42), (0, -.38, .5), (0, -.72, .34)]:
            d.ellipse([cx + dx * s - r * s, cy + dy * s - r * s, cx + dx * s + r * s, cy + dy * s + r * s], fill=(255, 190, 215))
        d.ellipse([cx - s * .14, cy - s * 1.18, cx + s * .14, cy - s * .9], fill=(220, 40, 70))
        for dx, dy in [(-.3, -.5), (.25, -.62), (.05, -.28), (-.55, -.18), (.55, -.2)]:
            d.ellipse([cx + dx * s - 4, cy + dy * s - 4, cx + dx * s + 4, cy + dy * s + 4], fill=accent2)
    elif kind == "castle":
        d.rectangle([cx - s * .85, cy - s * .1, cx + s * .85, cy + s * .95], fill=(120, 124, 140))
        d.rectangle([cx - s * .95, cy - s * .75, cx - s * .45, cy + s * .95], fill=(140, 145, 162))
        d.rectangle([cx + s * .45, cy - s * .75, cx + s * .95, cy + s * .95], fill=(140, 145, 162))
        d.rectangle([cx - s * .3, cy - s * .95, cx + s * .3, cy + s * .95], fill=(155, 160, 178))
        for x in (-0.95, -0.72, 0.45, 0.72, -0.3, -0.08, 0.14):
            d.rectangle([cx + x * s, cy - s * 1.12 if abs(x) < .35 else cy - s * .92,
                         cx + (x + .16) * s, cy - s * .95 if abs(x) < .35 else cy - s * .75], fill=(155, 160, 178))
        d.polygon([(cx, cy - s * 1.45), (cx + s * .5, cy - s * 1.28), (cx, cy - s * 1.1)], fill=accent)
        d.line([(cx, cy - s * 1.45), (cx, cy - s * 1.05)], fill=(240, 240, 240), width=max(3, int(s * .04)))
        d.rounded_rectangle([cx - s * .22, cy + s * .3, cx + s * .22, cy + s * .95], max(1,int(s * .14)), fill=(52, 40, 30))
        d.ellipse([cx - s * .78, cy - s * .45, cx - s * .6, cy - s * .15], fill=accent2)
        d.ellipse([cx + s * .6, cy - s * .45, cx + s * .78, cy - s * .15], fill=accent2)

    elif kind == "vault":
        d.rounded_rectangle([cx-s*.85,cy-s*.85,cx+s*.85,cy+s*.85],s*.16,fill=(70,58,96))
        d.rounded_rectangle([cx-s*.68,cy-s*.68,cx+s*.68,cy+s*.68],s*.12,fill=(96,80,130))
        d.ellipse([cx-s*.42,cy-s*.42,cx+s*.42,cy+s*.42],outline=accent,width=max(5,int(s*.09)))
        for a in range(0,360,60):
            import math as _m
            d.line([(cx,cy),(cx+_m.cos(_m.radians(a))*s*.42,cy+_m.sin(_m.radians(a))*s*.42)],fill=accent,width=max(4,int(s*.07)))
        d.ellipse([cx-s*.13,cy-s*.13,cx+s*.13,cy+s*.13],fill=accent2)
        for dx,dy in [(-.68,-.68),(.68,-.68),(-.68,.68),(.68,.68)]:
            d.ellipse([cx+dx*s-7,cy+dy*s-7,cx+dx*s+7,cy+dy*s+7],fill=accent)
    elif kind == "planet":
        d.ellipse([cx-s*.72,cy-s*.72,cx+s*.72,cy+s*.72],fill=(70,190,220))
        d.ellipse([cx-s*.55,cy-s*.5,cx-s*.05,cy-s*.02],fill=(90,220,140))
        d.ellipse([cx+s*.08,cy+s*.05,cx+s*.58,cy+s*.5],fill=(90,220,140))
        d.ellipse([cx-s*.15,cy+s*.35,cx+s*.25,cy+s*.68],fill=(120,235,160))
        d.arc([cx-s*1.05,cy-s*.38,cx+s*1.05,cy+s*.38],15,165,fill=accent2,width=max(5,int(s*.09)))
        d.polygon([(cx-s*.18,cy-s*.98),(cx+s*.02,cy-s*.72),(cx+s*.22,cy-s*.98)],fill=(70,200,110))
        d.rectangle([cx-s*.04,cy-s*.78,cx+s*.04,cy-s*.6],fill=(120,80,45))
        d.ellipse([cx+s*.55,cy-s*1.05,cx+s*.95,cy-s*.65],fill=(240,244,255))
    elif kind == "noodle":
        d.polygon([(cx-s*.9,cy-s*.05),(cx+s*.9,cy-s*.05),(cx+s*.55,cy+s*.8),(cx-s*.55,cy+s*.8)],fill=(220,70,55))
        d.ellipse([cx-s*.9,cy-s*.28,cx+s*.9,cy+s*.16],fill=(255,214,140))
        d.ellipse([cx-s*.72,cy-s*.2,cx+s*.72,cy+s*.08],fill=(255,190,90))
        for dx in (-.45,-.15,.15,.45):
            d.arc([cx+dx*s-s*.16,cy-s*.95,cx+dx*s+s*.16,cy-s*.1],180,360,fill=(255,240,200),width=max(4,int(s*.06)))
        d.line([(cx+s*.25,cy-s*.15),(cx+s*1.0,cy-s*1.05)],fill=(140,90,50),width=max(5,int(s*.07)))
        d.line([(cx+s*.5,cy-s*.1),(cx+s*1.12,cy-s*.85)],fill=(140,90,50),width=max(5,int(s*.07)))
        d.ellipse([cx-s*.62,cy-s*.32,cx-s*.28,cy-s*.02],fill=(255,255,255))
        d.ellipse([cx-s*.52,cy-s*.24,cx-s*.38,cy-s*.1],fill=(255,170,40))
        d.ellipse([cx+s*.05,cy-s*.3,cx+s*.4,cy-s*.02],fill=(90,210,120))
    elif kind == "lighthouse":
        d.polygon([(cx-s*.32,cy+s*.95),(cx+s*.32,cy+s*.95),(cx+s*.2,cy-s*.45),(cx-s*.2,cy-s*.45)],fill=(245,245,250))
        d.polygon([(cx-s*.27,cy+s*.25),(cx+s*.27,cy+s*.25),(cx+s*.24,cy-s*.05),(cx-s*.24,cy-s*.05)],fill=(230,60,60))
        d.polygon([(cx-s*.3,cy+s*.78),(cx+s*.3,cy+s*.78),(cx+s*.28,cy+s*.52),(cx-s*.28,cy+s*.52)],fill=(230,60,60))
        d.rectangle([cx-s*.24,cy-s*.72,cx+s*.24,cy-s*.42],fill=(40,44,60))
        d.ellipse([cx-s*.16,cy-s*.68,cx+s*.16,cy-s*.46],fill=accent)
        d.polygon([(cx-s*.3,cy-s*.72),(cx+s*.3,cy-s*.72),(cx,cy-s*1.05)],fill=(230,60,60))
        d.polygon([(cx+s*.16,cy-s*.66),(cx+s*1.15,cy-s*1.0),(cx+s*1.15,cy-s*.25)],fill=(255,230,140))
        d.polygon([(cx-s*.16,cy-s*.66),(cx-s*1.15,cy-s*1.0),(cx-s*1.15,cy-s*.25)],fill=(255,230,140))
        for dx in (-.7,0,.7):
            d.arc([cx+dx*s-s*.28,cy+s*.72,cx+dx*s+s*.28,cy+s*1.1],180,360,fill=accent2,width=max(4,int(s*.06)))
    elif kind == "teacup":
        d.polygon([(cx-s*.55,cy-s*1.0),(cx+s*.55,cy-s*1.0),(cx+s*.42,cy+s*.95),(cx-s*.42,cy+s*.95)],fill=(255,240,245))
        d.polygon([(cx-s*.5,cy-s*.25),(cx+s*.5,cy-s*.25),(cx+s*.42,cy+s*.95),(cx-s*.42,cy+s*.95)],fill=(240,170,120))
        d.polygon([(cx-s*.46,cy+s*.28),(cx+s*.46,cy+s*.28),(cx+s*.42,cy+s*.95),(cx-s*.42,cy+s*.95)],fill=(250,220,180))
        for dx,dy in [(-.25,.72),(0,.82),(.25,.72),(-.12,.6),(.14,.58)]:
            d.ellipse([cx+dx*s-s*.11,cy+dy*s-s*.11,cx+dx*s+s*.11,cy+dy*s+s*.11],fill=(60,40,50))
        d.line([(cx+s*.18,cy-s*.35),(cx+s*.62,cy-s*1.25)],fill=accent,width=max(9,int(s*.13)))
        d.rectangle([cx-s*.58,cy-s*1.08,cx+s*.58,cy-s*.94],fill=accent2)
        d.ellipse([cx-s*.3,cy-s*.78,cx+s*.05,cy-s*.45],fill=(255,255,255))
    elif kind == "gear":
        import math as _m
        for a in range(0,360,45):
            x=cx+_m.cos(_m.radians(a))*s*.78; y=cy+_m.sin(_m.radians(a))*s*.78
            d.rounded_rectangle([x-s*.17,y-s*.17,x+s*.17,y+s*.17],s*.05,fill=accent)
        d.ellipse([cx-s*.72,cy-s*.72,cx+s*.72,cy+s*.72],fill=accent)
        d.ellipse([cx-s*.5,cy-s*.5,cx+s*.5,cy+s*.5],fill=lerp_c(accent,(0,0,0),.22))
        d.ellipse([cx-s*.24,cy-s*.24,cx+s*.24,cy+s*.24],fill=(40,32,20))
        d.ellipse([cx-s*.1,cy-s*.1,cx+s*.1,cy+s*.1],fill=accent2)
        d.polygon(star_pts(cx+s*.78,cy-s*.82,s*.2),fill=accent2)
    elif kind == "mushroom":
        d.pieslice([cx-s*.95,cy-s*.95,cx+s*.95,cy+s*.35],180,360,fill=(232,60,60))
        d.rectangle([cx-s*.95,cy-s*.32,cx+s*.95,cy-s*.2],fill=(232,60,60))
        for dx,dy,r in [(-.5,-.55,.16),(.05,-.75,.2),(.55,-.5,.14),(-.15,-.38,.11)]:
            d.ellipse([cx+dx*s-r*s,cy+dy*s-r*s,cx+dx*s+r*s,cy+dy*s+r*s],fill=(255,245,230))
        d.polygon([(cx-s*.3,cy-s*.2),(cx+s*.3,cy-s*.2),(cx+s*.42,cy+s*.9),(cx-s*.42,cy+s*.9)],fill=(250,235,205))
        d.ellipse([cx-s*.13,cy+s*.22,cx-s*.02,cy+s*.36],fill=(60,40,30))
        d.ellipse([cx+s*.04,cy+s*.22,cx+s*.15,cy+s*.36],fill=(60,40,30))
        d.arc([cx-s*.16,cy+s*.3,cx+s*.18,cy+s*.62],20,160,fill=(60,40,30),width=max(3,int(s*.05)))
        for dx in (-.75,.75):
            d.polygon([(cx+dx*s,cy+s*.55),(cx+dx*s-s*.22,cy+s*.95),(cx+dx*s+s*.22,cy+s*.95)],fill=(90,210,120))
    elif kind == "penguin":
        d.ellipse([cx-s*.55,cy-s*.85,cx+s*.55,cy+s*.95],fill=(35,45,70))
        d.ellipse([cx-s*.36,cy-s*.35,cx+s*.36,cy+s*.82],fill=(250,250,255))
        d.ellipse([cx-s*.3,cy-s*.62,cx-s*.08,cy-s*.38],fill=(255,255,255))
        d.ellipse([cx+s*.08,cy-s*.62,cx+s*.3,cy-s*.38],fill=(255,255,255))
        d.ellipse([cx-s*.24,cy-s*.55,cx-s*.14,cy-s*.45],fill=(20,25,40))
        d.ellipse([cx+s*.14,cy-s*.55,cx+s*.24,cy-s*.45],fill=(20,25,40))
        d.polygon([(cx-s*.13,cy-s*.36),(cx+s*.13,cy-s*.36),(cx,cy-s*.16)],fill=(255,160,50))
        d.ellipse([cx-s*.85,cy-s*.25,cx-s*.45,cy+s*.45],fill=(35,45,70))
        d.ellipse([cx+s*.45,cy-s*.25,cx+s*.85,cy+s*.45],fill=(35,45,70))
        d.ellipse([cx-s*.42,cy+s*.82,cx-s*.05,cy+s*1.02],fill=(255,160,50))
        d.ellipse([cx+s*.05,cy+s*.82,cx+s*.42,cy+s*1.02],fill=(255,160,50))
        d.rounded_rectangle([cx-s*.3,cy+s*.28,cx+s*.3,cy+s*.72],s*.06,fill=(200,140,80))
        d.line([(cx,cy+s*.28),(cx,cy+s*.72)],fill=(150,100,55),width=max(3,int(s*.05)))
    elif kind == "aqueduct":
        d.rectangle([cx-s*1.05,cy-s*.62,cx+s*1.05,cy-s*.42],fill=(210,180,130))
        d.rectangle([cx-s*1.05,cy-s*.78,cx+s*1.05,cy-s*.62],fill=accent)
        for dx in (-.82,-.28,.28,.82):
            d.rectangle([cx+dx*s-s*.11,cy-s*.42,cx+dx*s+s*.11,cy+s*.9],fill=(196,164,112))
        for dx in (-.55,0,.55):
            d.pieslice([cx+dx*s-s*.27,cy-s*.42,cx+dx*s+s*.27,cy+s*.35],180,360,fill=(0,0,0,0))
            d.arc([cx+dx*s-s*.27,cy-s*.42,cx+dx*s+s*.27,cy+s*.35],180,360,fill=(170,138,92),width=max(6,int(s*.1)))
        d.rectangle([cx-s*1.05,cy+s*.88,cx+s*1.05,cy+s*1.0],fill=(120,200,110))
        d.ellipse([cx-s*.2,cy-s*1.15,cx+s*.2,cy-s*.82],fill=accent2)
    elif kind == "dragon":
        d.ellipse([cx-s*.75,cy-s*.7,cx+s*.75,cy+s*.8],fill=(70,200,120))
        d.ellipse([cx-s*.5,cy+s*.05,cx+s*.5,cy+s*.75],fill=(180,245,190))
        for dx in (-.45,0,.45):
            d.polygon([(cx+dx*s-s*.14,cy-s*.62),(cx+dx*s+s*.14,cy-s*.62),(cx+dx*s,cy-s*1.05)],fill=(255,230,160))
        d.ellipse([cx-s*.48,cy-s*.48,cx-s*.16,cy-s*.14],fill=(255,255,255))
        d.ellipse([cx+s*.16,cy-s*.48,cx+s*.48,cy-s*.14],fill=(255,255,255))
        d.ellipse([cx-s*.38,cy-s*.38,cx-s*.24,cy-s*.24],fill=(25,40,30))
        d.ellipse([cx+s*.24,cy-s*.38,cx+s*.38,cy-s*.24],fill=(25,40,30))
        d.arc([cx-s*.42,cy-s*.05,cx+s*.42,cy+s*.62],15,165,fill=(40,90,60),width=max(5,int(s*.07)))
        for dx in (-.3,-.1,.1,.3):
            d.polygon([(cx+dx*s-s*.07,cy+s*.3),(cx+dx*s+s*.07,cy+s*.3),(cx+dx*s,cy+s*.52)],fill=(255,255,255))
        d.ellipse([cx-s*.95,cy-s*.15,cx-s*.62,cy+s*.3],fill=(240,160,190))
        d.ellipse([cx+s*.62,cy-s*.15,cx+s*.95,cy+s*.3],fill=(240,160,190))
    elif kind == "ghostkey":
        d.pieslice([cx-s*.55,cy-s*.95,cx+s*.55,cy+s*.15],180,360,fill=(235,245,255))
        d.rectangle([cx-s*.55,cy-s*.4,cx+s*.55,cy+s*.55],fill=(235,245,255))
        for i in range(4):
            x=cx-s*.55+i*s*.275
            d.polygon([(x,cy+s*.55),(x+s*.275,cy+s*.55),(x+s*.14,cy+s*.82)],fill=(235,245,255))
        d.ellipse([cx-s*.34,cy-s*.55,cx-s*.12,cy-s*.28],fill=(30,34,70))
        d.ellipse([cx+s*.12,cy-s*.55,cx+s*.34,cy-s*.28],fill=(30,34,70))
        d.ellipse([cx-s*.11,cy-s*.12,cx+s*.11,cy+s*.16],fill=(30,34,70))
        d.ellipse([cx-s*.52,cy-s*.2,cx-s*.3,cy+s*.02],fill=(255,180,200))
        d.ellipse([cx+s*.3,cy-s*.2,cx+s*.52,cy+s*.02],fill=(255,180,200))
        d.ellipse([cx+s*.28,cy+s*.42,cx+s*.72,cy+s*.86],outline=accent2,width=max(6,int(s*.1)))
        d.line([(cx+s*.62,cy+s*.72),(cx+s*1.02,cy+s*1.05)],fill=accent2,width=max(7,int(s*.11)))
        d.line([(cx+s*.88,cy+s*.9),(cx+s*1.08,cy+s*.78)],fill=accent2,width=max(6,int(s*.09)))
        d.line([(cx+s*.98,cy+s*1.0),(cx+s*1.16,cy+s*.9)],fill=accent2,width=max(6,int(s*.09)))
    elif kind == "sonar":
        for r in (.95,.68,.42):
            d.arc([cx-r*s,cy-r*s,cx+r*s,cy+r*s],200,340,fill=accent,width=max(4,int(s*.06)))
            d.arc([cx-r*s,cy-r*s,cx+r*s,cy+r*s],20,160,fill=accent,width=max(4,int(s*.06)))
        d.rounded_rectangle([cx-s*.62,cy+s*.05,cx+s*.62,cy+s*.72],s*.1,fill=(150,96,52))
        d.pieslice([cx-s*.62,cy-s*.42,cx+s*.62,cy+s*.42],180,360,fill=(176,116,64))
        d.rectangle([cx-s*.12,cy-s*.4,cx+s*.12,cy+s*.72],fill=accent2)
        d.ellipse([cx-s*.14,cy+s*.08,cx+s*.14,cy+s*.38],fill=(255,230,150))
        for dx,dy in [(-.35,.45),(0,.55),(.35,.45)]:
            d.ellipse([cx+dx*s-8,cy+dy*s-8,cx+dx*s+8,cy+dy*s+8],fill=accent2)
        d.polygon(star_pts(cx,cy-s*.72,s*.18),fill=accent2)
    elif kind == "paperplane":
        d.polygon([(cx-s*1.05,cy+s*.55),(cx+s*1.05,cy-s*.75),(cx-s*.05,cy+s*.15)],fill=(250,250,255))
        d.polygon([(cx-s*1.05,cy+s*.55),(cx+s*1.05,cy-s*.75),(cx+s*.25,cy+s*.75)],fill=(215,228,245))
        d.polygon([(cx-s*.05,cy+s*.15),(cx+s*1.05,cy-s*.75),(cx+s*.25,cy+s*.75)],fill=(235,242,252))
        d.line([(cx-s*1.05,cy+s*.55),(cx+s*1.05,cy-s*.75)],fill=(170,190,220),width=max(3,int(s*.04)))
        for i in range(3):
            x=cx-s*.95+i*s*.34; y=cy+s*.78+i*s*.1
            d.arc([x-s*.16,y-s*.14,x+s*.16,y+s*.14],0,300,fill=accent,width=max(4,int(s*.05)))
        d.rounded_rectangle([cx+s*.42,cy+s*.42,cx+s*1.02,cy+s*1.0],s*.07,fill=accent)
        d.rectangle([cx+s*.55,cy+s*.56,cx+s*.9,cy+s*.66],fill=(40,30,30))
        d.ellipse([cx-s*.85,cy-s*.85,cx-s*.45,cy-s*.45],fill=(255,255,255))
        d.ellipse([cx-s*.62,cy-s*.95,cx-s*.12,cy-s*.5],fill=(255,255,255))
    elif kind == "robotflower":
        d.rounded_rectangle([cx-s*.55,cy-s*.78,cx+s*.55,cy+s*.05],s*.16,fill=(200,212,228))
        d.rounded_rectangle([cx-s*.42,cy-s*.64,cx+s*.42,cy-s*.1],s*.12,fill=(30,44,66))
        d.ellipse([cx-s*.3,cy-s*.52,cx-s*.08,cy-s*.3],fill=accent2)
        d.ellipse([cx+s*.08,cy-s*.52,cx+s*.3,cy-s*.3],fill=accent2)
        d.arc([cx-s*.2,cy-s*.38,cx+s*.2,cy-s*.02],20,160,fill=accent2,width=max(4,int(s*.06)))
        d.line([(cx,cy-s*.78),(cx,cy-s*1.02)],fill=(200,212,228),width=max(5,int(s*.07)))
        d.ellipse([cx-s*.1,cy-s*1.16,cx+s*.1,cy-s*.96],fill=accent)
        d.rounded_rectangle([cx-s*.42,cy+s*.12,cx+s*.42,cy+s*.78],s*.12,fill=(170,186,208))
        d.ellipse([cx-s*.16,cy+s*.3,cx+s*.16,cy+s*.62],fill=accent)
        d.line([(cx-s*.42,cy+s*.3),(cx-s*.85,cy+s*.62)],fill=(200,212,228),width=max(9,int(s*.13)))
        d.line([(cx+s*.42,cy+s*.3),(cx+s*.82,cy-s*.05)],fill=(200,212,228),width=max(9,int(s*.13)))
        for dx,dy in [(.86,-.28),(.98,-.05),(.74,-.02)]:
            d.ellipse([cx+dx*s-s*.13,cy+dy*s-s*.13,cx+dx*s+s*.13,cy+dy*s+s*.13],fill=accent)
        d.ellipse([cx+s*.73,cy-s*.27,cx+s*.97,cy-s*.03],fill=accent2)
        for dx in (-.25,.25):
            d.line([(cx+dx*s,cy+s*.78),(cx+dx*s,cy+s*1.02)],fill=(140,158,182),width=max(8,int(s*.11)))
    elif kind == "crystal":
        d.polygon([(cx,cy-s*1.1),(cx+s*.42,cy-s*.25),(cx+s*.3,cy+s*.85),(cx-s*.3,cy+s*.85),(cx-s*.42,cy-s*.25)],fill=accent)
        d.polygon([(cx,cy-s*1.1),(cx+s*.42,cy-s*.25),(cx,cy+s*.1)],fill=lerp_c(accent,(255,255,255),.45))
        d.polygon([(cx-s*.72,cy-s*.45),(cx-s*.34,cy-s*.05),(cx-s*.42,cy+s*.85),(cx-s*.85,cy+s*.85)],fill=accent2)
        d.polygon([(cx+s*.72,cy-s*.3),(cx+s*.38,cy+s*.1),(cx+s*.45,cy+s*.85),(cx+s*.88,cy+s*.85)],fill=lerp_c(accent,(120,90,255),.4))
        d.polygon([(cx-s*1.0,cy+s*.85),(cx+s*1.0,cy+s*.85),(cx+s*.8,cy+s*1.05),(cx-s*.8,cy+s*1.05)],fill=(60,56,90))
        for dx,dy in [(-.85,-.8),(.8,-.95),(.95,-.3)]:
            d.polygon(star_pts(cx+dx*s,cy+dy*s,s*.14),fill=(255,240,190))
    elif kind == "socks":
        def sock(ox,oy,col,pat):
            d.rounded_rectangle([cx+ox*s-s*.2,cy+oy*s-s*.85,cx+ox*s+s*.2,cy+oy*s+s*.25],s*.12,fill=col)
            d.pieslice([cx+ox*s-s*.2,cy+oy*s-s*.15,cx+ox*s+s*.62,cy+oy*s+s*.62],0,180,fill=col)
            d.rectangle([cx+ox*s-s*.2,cy+oy*s-s*.85,cx+ox*s+s*.2,cy+oy*s-s*.62],fill=(255,255,255))
            if pat=="stripes":
                for i in range(3):
                    d.rectangle([cx+ox*s-s*.2,cy+oy*s-s*.45+i*s*.3,cx+ox*s+s*.2,cy+oy*s-s*.3+i*s*.3],fill=(255,255,255))
            elif pat=="dots":
                for dx,dy in [(-.08,-.4),(.08,-.12),(-.08,.16)]:
                    d.ellipse([cx+(ox+dx)*s-9,cy+(oy+dy)*s-9,cx+(ox+dx)*s+9,cy+(oy+dy)*s+9],fill=(255,255,255))
            else:
                d.polygon(star_pts(cx+ox*s,cy+oy*s-s*.15,s*.17),fill=(255,255,255))
        sock(-.42,.05,accent,"stripes")
        sock(.28,-.12,accent2,"dots")
        sock(-.05,.32,(255,120,160),"star")
    elif kind == "helicopter":
        d.ellipse([cx-s*.78,cy-s*.42,cx+s*.42,cy+s*.42],fill=(240,120,60))
        d.ellipse([cx-s*.62,cy-s*.34,cx-s*.05,cy+s*.18],fill=(170,230,255))
        d.polygon([(cx+s*.35,cy-s*.12),(cx+s*1.08,cy-s*.3),(cx+s*1.08,cy+s*.05),(cx+s*.35,cy+s*.18)],fill=(220,100,50))
        d.polygon([(cx+s*.92,cy-s*.62),(cx+s*1.12,cy-s*.62),(cx+s*1.08,cy-s*.05),(cx+s*.95,cy-s*.2)],fill=accent2)
        d.line([(cx-s*1.05,cy-s*.68),(cx+s*.75,cy-s*.68)],fill=(230,236,245),width=max(6,int(s*.08)))
        d.line([(cx-s*.18,cy-s*.68),(cx-s*.18,cy-s*.42)],fill=(120,130,145),width=max(6,int(s*.08)))
        d.line([(cx-s*.55,cy+s*.62),(cx+s*.25,cy+s*.62)],fill=(120,130,145),width=max(5,int(s*.07)))
        d.line([(cx-s*.4,cy+s*.4),(cx-s*.45,cy+s*.62)],fill=(120,130,145),width=max(5,int(s*.06)))
        d.line([(cx+s*.1,cy+s*.4),(cx+s*.15,cy+s*.62)],fill=(120,130,145),width=max(5,int(s*.06)))
        d.line([(cx-s*.18,cy+s*.42),(cx-s*.18,cy+s*.95)],fill=(255,240,200),width=max(4,int(s*.05)))
        d.arc([cx-s*.34,cy+s*.82,cx-s*.02,cy+s*1.14],180,420,fill=accent2,width=max(5,int(s*.07)))
        d.polygon([(cx-s*1.05,cy+s*1.05),(cx-s*.55,cy+s*.72),(cx,cy+s*1.02),(cx+s*.5,cy+s*.78),(cx+s*1.05,cy+s*1.05)],fill=(255,90,40))
    elif kind == "shield":
        d.polygon([(cx-s*.72,cy-s*.82),(cx+s*.72,cy-s*.82),(cx+s*.72,cy+s*.05),(cx,cy+s*1.02),(cx-s*.72,cy+s*.05)],fill=(190,200,218))
        d.polygon([(cx-s*.58,cy-s*.68),(cx+s*.58,cy-s*.68),(cx+s*.58,cy+s*.02),(cx,cy+s*.82),(cx-s*.58,cy+s*.02)],fill=(90,120,190))
        d.rectangle([cx-s*.58,cy-s*.68,cx+s*.58,cy-s*.34],fill=accent)
        d.ellipse([cx-s*.3,cy-s*.28,cx+s*.3,cy+s*.32],fill=(255,252,245))
        d.ellipse([cx-s*.16,cy-s*.14,cx+s*.16,cy+s*.18],fill=(255,175,50))
        d.rounded_rectangle([cx-s*.42,cy-s*1.12,cx+s*.42,cy-s*.86],s*.1,fill=(240,190,110))
        d.ellipse([cx-s*.2,cy-s*1.02,cx+s*.2,cy-s*.8],fill=(255,220,150))
        for dx in (-.85,.85):
            d.polygon(star_pts(cx+dx*s,cy-s*.55,s*.15),fill=accent2)
    elif kind == "mooncheese":
        d.ellipse([cx-s*.85,cy-s*.85,cx+s*.85,cy+s*.85],fill=(255,214,110))
        d.ellipse([cx-s*.6,cy-s*.62,cx-s*.18,cy-s*.2],fill=(240,190,80))
        d.ellipse([cx+s*.15,cy-s*.5,cx+s*.48,cy-s*.17],fill=(240,190,80))
        d.ellipse([cx-s*.42,cy+s*.18,cx+s*.02,cy+s*.62],fill=(240,190,80))
        d.ellipse([cx+s*.3,cy+s*.28,cx+s*.62,cy+s*.6],fill=(240,190,80))
        d.ellipse([cx-s*.12,cy-s*.18,cx+s*.14,cy+s*.08],fill=(245,200,95))
        d.polygon([(cx+s*.55,cy-s*1.05),(cx+s*.78,cy-s*.55),(cx+s*.45,cy-s*.6)],fill=(200,208,224))
        d.line([(cx+s*.6,cy-s*.62),(cx+s*.35,cy-s*.25)],fill=(150,160,180),width=max(7,int(s*.09)))
        d.polygon(star_pts(cx-s*.95,cy-s*.95,s*.15),fill=accent2)
        d.polygon(star_pts(cx+s*.95,cy+s*.85,s*.13),fill=accent2)
    elif kind == "traffic":
        d.rounded_rectangle([cx-s*.3,cy-s*1.05,cx+s*.3,cy+s*1.05],s*.14,fill=(40,44,56))
        for i,dy in enumerate((-.68,0,.68)):
            col=[(240,70,60),(255,200,60),(80,220,120)][i]
            d.ellipse([cx-s*.19,cy+dy*s-s*.19,cx+s*.19,cy+dy*s+s*.19],fill=col)
        d.rounded_rectangle([cx-s*1.05,cy+s*.28,cx-s*.42,cy+s*.72],s*.12,fill=accent2)
        d.rounded_rectangle([cx-s*.92,cy+s*.08,cx-s*.55,cy+s*.34],s*.08,fill=(170,230,255))
        for dx in (-.88,-.55):
            d.ellipse([cx+dx*s-s*.1,cy+s*.62,cx+dx*s+s*.1,cy+s*.84],fill=(30,32,40))
        d.rounded_rectangle([cx+s*.42,cy-s*.72,cx+s*1.05,cy-s*.28],s*.12,fill=(255,130,110))
        d.rounded_rectangle([cx+s*.55,cy-s*.92,cx+s*.92,cy-s*.66],s*.08,fill=(170,230,255))
        for dx in (.55,.88):
            d.ellipse([cx+dx*s-s*.1,cy-s*.38,cx+dx*s+s*.1,cy-s*.16],fill=(30,32,40))

    elif kind == "wizardhat":
        d.polygon([(cx-s*.15,cy-s*1.15),(cx+s*.55,cy+s*.35),(cx-s*.55,cy+s*.35)],fill=(86,60,180))
        d.polygon([(cx-s*.15,cy-s*1.15),(cx+s*.2,cy+s*.35),(cx-s*.55,cy+s*.35)],fill=(110,82,210))
        d.ellipse([cx-s*.95,cy+s*.22,cx+s*.95,cy+s*.62],fill=(70,48,150))
        d.rectangle([cx-s*.48,cy+s*.02,cx+s*.48,cy+s*.34],fill=accent)
        d.rectangle([cx-s*.16,cy+s*.02,cx+s*.16,cy+s*.34],fill=(90,60,30))
        for dx,dy,r in [(-.25,-.55,.16),(.18,-.2,.13),(-.05,.55,.12)]:
            d.polygon(star_pts(cx+dx*s,cy+dy*s,r*s),fill=(255,240,180))
        d.ellipse([cx-s*.28,cy+s*.62,cx+s*.28,cy+s*1.05],fill=(255,220,190))
        d.arc([cx-s*.2,cy+s*.72,cx+s*.2,cy+s*1.12],20,160,fill=(240,240,245),width=max(7,int(s*.16)))
        d.line([(cx+s*.72,cy+s*.9),(cx+s*.95,cy-s*.1)],fill=(150,100,55),width=max(6,int(s*.08)))
        d.polygon(star_pts(cx+s*.98,cy-s*.22,s*.2),fill=accent)
    elif kind == "lagoon":
        for i in range(4):
            y=cy-s*.1+i*s*.34
            d.arc([cx-s*1.05,y-s*.22,cx-s*.25,y+s*.22],0,180,fill=accent2,width=max(5,int(s*.07)))
            d.arc([cx-s*.25,y-s*.22,cx+s*.55,y+s*.22],0,180,fill=accent2,width=max(5,int(s*.07)))
            d.arc([cx+s*.55,y-s*.22,cx+s*1.1,y+s*.22],0,180,fill=(140,230,255),width=max(5,int(s*.07)))
        d.polygon([(cx-s*.85,cy-s*.25),(cx+s*.55,cy-s*.25),(cx+s*.3,cy+s*.3),(cx-s*.55,cy+s*.3)],fill=(180,110,60))
        d.rectangle([cx-s*.92,cy-s*.38,cx+s*.62,cy-s*.22],fill=(140,82,42))
        d.line([(cx-s*.15,cy-s*.38),(cx-s*.15,cy-s*1.05)],fill=(120,80,45),width=max(6,int(s*.08)))
        d.polygon([(cx-s*.1,cy-s*1.05),(cx-s*.1,cy-s*.45),(cx+s*.55,cy-s*.45)],fill=(255,250,240))
        d.polygon([(cx-s*.2,cy-s*1.0),(cx-s*.2,cy-s*.5),(cx-s*.72,cy-s*.5)],fill=accent)
        d.ellipse([cx+s*.55,cy+s*.45,cx+s*1.02,cy+s*.82],fill=(70,190,120))
        d.ellipse([cx+s*.9,cy+s*.5,cx+s*1.12,cy+s*.72],fill=(120,220,160))
        d.ellipse([cx+s*.62,cy+s*.52,cx+s*.95,cy+s*.75],fill=(50,150,95))
        d.polygon([(cx-s*.95,cy+s*.75),(cx-s*.7,cy+s*.55),(cx-s*.62,cy+s*.85)],fill=(255,140,90))
        d.ellipse([cx-s*1.05,cy+s*.62,cx-s*.72,cy+s*.9],fill=(255,170,110))
    elif kind == "golf":
        d.ellipse([cx-s*1.05,cy+s*.35,cx+s*1.05,cy+s*1.0],fill=(70,180,90))
        d.ellipse([cx-s*.8,cy+s*.5,cx+s*.8,cy+s*.95],fill=(95,205,110))
        d.line([(cx+s*.35,cy+s*.62),(cx+s*.35,cy-s*.75)],fill=(245,245,245),width=max(5,int(s*.06)))
        d.polygon([(cx+s*.35,cy-s*.78),(cx+s*1.0,cy-s*.55),(cx+s*.35,cy-s*.32)],fill=(240,70,60))
        d.ellipse([cx+s*.18,cy+s*.55,cx+s*.52,cy+s*.72],fill=(30,70,40))
        d.ellipse([cx-s*.72,cy+s*.28,cx-s*.28,cy+s*.72],fill=(255,255,255))
        d.ellipse([cx-s*.62,cy+s*.38,cx-s*.5,cy+s*.5],fill=(210,220,230))
        d.ellipse([cx-s*.45,cy+s*.52,cx-s*.33,cy+s*.64],fill=(210,220,230))
        d.line([(cx-s*1.0,cy-s*.85),(cx-s*.62,cy+s*.45)],fill=(90,95,110),width=max(7,int(s*.09)))
        d.polygon([(cx-s*.72,cy+s*.4),(cx-s*.38,cy+s*.62),(cx-s*.7,cy+s*.68)],fill=(120,128,145))
        for dx,dy in [(-.15,.85),(.65,.9),(-.9,.95)]:
            d.polygon(star_pts(cx+dx*s,cy+dy*s,s*.09),fill=(255,255,200))
    elif kind == "bowling":
        for dx,dy in [(-.55,-.75),(0,-.85),(.55,-.75),(-.28,-.25),(.28,-.25),(0,.25)]:
            x,y=cx+dx*s,cy+dy*s
            d.polygon([(x-s*.13,y-s*.32),(x+s*.13,y-s*.32),(x+s*.2,y+s*.3),(x-s*.2,y+s*.3)],fill=(250,250,255))
            d.ellipse([x-s*.14,y-s*.48,x+s*.14,y-s*.18],fill=(250,250,255))
            d.rectangle([x-s*.15,y-s*.28,x+s*.15,y-s*.14],fill=(235,60,70))
        d.ellipse([cx-s*.52,cy+s*.28,cx+s*.52,cy+s*1.32],fill=(60,40,140))
        d.ellipse([cx-s*.38,cy+s*.42,cx-s*.02,cy+s*.78],fill=(110,84,200))
        for dx,dy in [(.12,.62),(.3,.8),(.08,.92)]:
            d.ellipse([cx+dx*s-s*.09,cy+dy*s-s*.09,cx+dx*s+s*.09,cy+dy*s+s*.09],fill=(24,16,60))
        d.arc([cx-s*.52,cy+s*.28,cx+s*.52,cy+s*1.32],200,320,fill=accent2,width=max(5,int(s*.06)))
    elif kind == "billiards":
        d.rounded_rectangle([cx-s*1.1,cy-s*.72,cx+s*1.1,cy+s*.72],s*.14,fill=(120,76,42))
        d.rounded_rectangle([cx-s*.96,cy-s*.58,cx+s*.96,cy+s*.58],s*.1,fill=(24,130,80))
        for dx,dy in [(-.96,-.58),(0,-.58),(.96,-.58),(-.96,.58),(0,.58),(.96,.58)]:
            d.ellipse([cx+dx*s-s*.13,cy+dy*s-s*.13,cx+dx*s+s*.13,cy+dy*s+s*.13],fill=(20,20,24))
        balls=[(-.55,0,(255,255,255),""),(.25,-.22,(245,200,50),"1"),(.55,.05,(220,60,60),"3"),(.25,.3,(60,90,220),"2"),(.72,-.3,(30,30,36),"8")]
        for dx,dy,col,num in balls:
            x,y=cx+dx*s,cy+dy*s
            d.ellipse([x-s*.17,y-s*.17,x+s*.17,y+s*.17],fill=col)
            if num:
                d.ellipse([x-s*.1,y-s*.1,x+s*.1,y+s*.1],fill=(255,255,255))
                d.text((x,y),num,font=font(int(s*.17)),fill=(30,30,40),anchor="mm")
        d.line([(cx-s*1.05,cy-s*.95),(cx-s*.68,cy-s*.08)],fill=(220,180,120),width=max(7,int(s*.08)))
        d.line([(cx-s*1.05,cy-s*.95),(cx-s*.88,cy-s*.52)],fill=(70,120,200),width=max(8,int(s*.09)))
    elif kind == "archery":
        for r,col in [(1.0,(250,250,250)),(.78,(40,40,48)),(.56,(70,140,230)),(.36,(235,60,60)),(.17,(255,205,60))]:
            d.ellipse([cx-r*s,cy-r*s,cx+r*s,cy+r*s],fill=col)
        d.line([(cx-s*1.15,cy+s*1.05),(cx-s*.05,cy+s*.05)],fill=(170,115,60),width=max(6,int(s*.07)))
        d.polygon([(cx-s*.12,cy+s*.12),(cx+s*.1,cy-s*.02),(cx-s*.02,cy-s*.1)],fill=(90,95,110))
        d.polygon([(cx-s*1.15,cy+s*1.05),(cx-s*.82,cy+s*.98),(cx-s*.98,cy+s*.72)],fill=accent2)
        d.polygon([(cx-s*1.15,cy+s*1.05),(cx-s*1.02,cy+s*.72),(cx-s*.78,cy+s*.9)],fill=accent)
        d.arc([cx-s*1.25,cy-s*1.05,cx-s*.15,cy+s*1.05],95,265,fill=(150,95,50),width=max(8,int(s*.1)))
        d.line([(cx-s*.92,cy-s*1.0),(cx-s*.92,cy+s*1.0)],fill=(240,240,240),width=max(3,int(s*.04)))
    elif kind == "penalty":
        d.rectangle([cx-s*1.05,cy-s*.85,cx+s*1.05,cy+s*.55],outline=(255,255,255),width=max(7,int(s*.09)))
        for i in range(-3,4):
            d.line([(cx+i*s*.3,cy-s*.85),(cx+i*s*.3,cy+s*.55)],fill=(255,255,255,120),width=2)
        for i in range(3):
            d.line([(cx-s*1.05,cy-s*.5+i*s*.35),(cx+s*1.05,cy-s*.5+i*s*.35)],fill=(255,255,255,120),width=2)
        d.ellipse([cx-s*.16,cy-s*.62,cx+s*.16,cy-s*.3],fill=(255,220,190))
        d.rounded_rectangle([cx-s*.3,cy-s*.32,cx+s*.3,cy+s*.35],s*.1,fill=(245,180,40))
        d.line([(cx-s*.28,cy-s*.15),(cx-s*.85,cy-s*.55)],fill=(245,180,40),width=max(11,int(s*.15)))
        d.line([(cx+s*.28,cy-s*.15),(cx+s*.85,cy-s*.55)],fill=(245,180,40),width=max(11,int(s*.15)))
        d.ellipse([cx-s*.98,cy-s*.68,cx-s*.72,cy-s*.42],fill=(40,40,48))
        d.ellipse([cx+s*.72,cy-s*.68,cx+s*.98,cy-s*.42],fill=(40,40,48))
        d.line([(cx-s*.14,cy+s*.35),(cx-s*.42,cy+s*.95)],fill=(40,44,60),width=max(11,int(s*.15)))
        d.line([(cx+s*.14,cy+s*.35),(cx+s*.42,cy+s*.95)],fill=(40,44,60),width=max(11,int(s*.15)))
        d.ellipse([cx+s*.55,cy+s*.55,cx+s*1.05,cy+s*1.05],fill=(255,255,255))
        d.polygon([(cx+s*.8,cy+s*.66),(cx+s*.94,cy+s*.8),(cx+s*.86,cy+s*.95),(cx+s*.7,cy+s*.95),(cx+s*.66,cy+s*.8)],fill=(30,30,38))
    elif kind == "hoops":
        d.rounded_rectangle([cx-s*.72,cy-s*1.05,cx+s*.72,cy-s*.25],s*.06,fill=(250,250,255),outline=(220,90,50),width=max(5,int(s*.06)))
        d.rectangle([cx-s*.3,cy-s*.78,cx+s*.3,cy-s*.32],outline=(220,90,50),width=max(5,int(s*.06)))
        d.ellipse([cx-s*.42,cy-s*.42,cx+s*.42,cy-s*.14],outline=(235,90,40),width=max(8,int(s*.1)))
        for i in range(-2,3):
            d.line([(cx+i*s*.17,cy-s*.2),(cx+i*s*.1,cy+s*.38)],fill=(255,255,255),width=max(3,int(s*.04)))
        for i in range(3):
            y=cy-s*.05+i*s*.18
            d.arc([cx-s*.36,y-s*.12,cx+s*.36,y+s*.12],0,180,fill=(255,255,255),width=max(3,int(s*.035)))
        d.ellipse([cx-s*.55,cy+s*.45,cx+s*.55,cy+s*1.55],fill=(245,130,50))
        d.arc([cx-s*.55,cy+s*.45,cx+s*.55,cy+s*1.55],0,360,fill=(120,55,25),width=max(4,int(s*.05)))
        d.line([(cx-s*.55,cy+s*1.0),(cx+s*.55,cy+s*1.0)],fill=(120,55,25),width=max(4,int(s*.05)))
        d.line([(cx,cy+s*.45),(cx,cy+s*1.55)],fill=(120,55,25),width=max(4,int(s*.05)))
        d.arc([cx-s*.95,cy+s*.5,cx+s*.05,cy+s*1.5],270,90,fill=(120,55,25),width=max(4,int(s*.05)))
        d.arc([cx-s*.05,cy+s*.5,cx+s*.95,cy+s*1.5],90,270,fill=(120,55,25),width=max(4,int(s*.05)))
    elif kind == "pingpong":
        d.polygon([(cx-s*1.1,cy+s*.55),(cx+s*1.1,cy+s*.55),(cx+s*.8,cy-s*.35),(cx-s*.8,cy-s*.35)],fill=(30,90,170))
        d.line([(cx-s*1.1,cy+s*.55),(cx+s*1.1,cy+s*.55)],fill=(255,255,255),width=max(5,int(s*.06)))
        d.line([(cx,cy+s*.55),(cx,cy-s*.35)],fill=(255,255,255),width=max(3,int(s*.04)))
        d.rectangle([cx-s*.95,cy-s*.02,cx+s*.95,cy+s*.1],fill=(240,245,250))
        for i in range(-6,7):
            d.line([(cx+i*s*.15,cy-s*.02),(cx+i*s*.15,cy+s*.1)],fill=(160,180,205),width=2)
        d.ellipse([cx-s*.95,cy-s*1.05,cx-s*.05,cy-s*.15],fill=(220,55,60))
        d.ellipse([cx-s*.85,cy-s*.95,cx-s*.15,cy-s*.25],fill=(240,80,85))
        d.polygon([(cx-s*.62,cy-s*.22),(cx-s*.38,cy-s*.22),(cx-s*.3,cy+s*.45),(cx-s*.7,cy+s*.45)],fill=(190,140,90))
        d.ellipse([cx+s*.35,cy-s*.85,cx+s*.75,cy-s*.45],fill=(255,255,255))
        d.arc([cx+s*.1,cy-s*.6,cx+s*.85,cy+s*.15],200,320,fill=accent2,width=max(4,int(s*.05)))
        d.arc([cx+s*.45,cy-s*.35,cx+s*1.1,cy+s*.35],200,320,fill=accent2,width=max(4,int(s*.05)))
    elif kind == "ski":
        d.polygon([(cx-s*1.1,cy+s*1.05),(cx,cy-s*1.1),(cx+s*1.1,cy+s*1.05)],fill=(245,250,255))
        d.polygon([(cx-s*.35,cy-s*.42),(cx,cy-s*1.1),(cx+s*.35,cy-s*.42),(cx+s*.15,cy-s*.55),(cx,cy-s*.4),(cx-s*.15,cy-s*.55)],fill=(255,255,255))
        for dx,dy,col in [(-.62,.25,(240,70,60)),(-.3,.55,(240,70,60)),(.38,.1,(40,110,220)),(.68,.45,(40,110,220))]:
            x,y=cx+dx*s,cy+dy*s
            d.line([(x,y),(x,y+s*.5)],fill=col,width=max(6,int(s*.07)))
            d.polygon([(x,y),(x+s*.3,y+s*.1),(x,y+s*.22)],fill=col)
        d.ellipse([cx-s*.14,cy-s*.28,cx+s*.14,cy],fill=(255,220,190))
        d.arc([cx-s*.16,cy-s*.34,cx+s*.16,cy-s*.02],180,360,fill=(240,70,60),width=max(9,int(s*.14)))
        d.line([(cx,cy),(cx-s*.08,cy+s*.45)],fill=(40,110,220),width=max(13,int(s*.17)))
        d.line([(cx-s*.05,cy+s*.12),(cx-s*.55,cy+s*.38)],fill=(40,110,220),width=max(10,int(s*.13)))
        d.line([(cx-s*.02,cy+s*.12),(cx+s*.48,cy+s*.3)],fill=(40,110,220),width=max(10,int(s*.13)))
        d.line([(cx-s*.08,cy+s*.45),(cx-s*.35,cy+s*.82)],fill=(35,40,60),width=max(11,int(s*.14)))
        d.line([(cx-s*.08,cy+s*.45),(cx+s*.22,cy+s*.8)],fill=(35,40,60),width=max(11,int(s*.14)))
        d.line([(cx-s*.62,cy+s*.95),(cx-s*.05,cy+s*.88)],fill=(240,70,60),width=max(7,int(s*.09)))
        d.line([(cx-s*.05,cy+s*.98),(cx+s*.52,cy+s*.9)],fill=(240,70,60),width=max(7,int(s*.09)))
        d.line([(cx-s*.55,cy+s*.38),(cx-s*.72,cy+s*.85)],fill=(120,130,145),width=max(4,int(s*.05)))
        d.line([(cx+s*.48,cy+s*.3),(cx+s*.62,cy+s*.78)],fill=(120,130,145),width=max(4,int(s*.05)))
    elif kind == "surf":
        d.arc([cx-s*1.25,cy-s*1.25,cx+s*1.05,cy+s*1.05],95,300,fill=(30,170,220),width=max(18,int(s*.34)))
        d.arc([cx-s*.95,cy-s*.95,cx+s*.8,cy+s*.8],95,300,fill=(90,215,245),width=max(12,int(s*.22)))
        d.arc([cx-s*.62,cy-s*.62,cx+s*.52,cy+s*.52],95,300,fill=(220,250,255),width=max(8,int(s*.13)))
        for i in range(4):
            y=cy+s*.62+i*s*.16
            d.arc([cx-s*1.05,y-s*.18,cx-s*.25,y+s*.18],0,180,fill=accent2,width=max(5,int(s*.07)))
            d.arc([cx-s*.25,y-s*.18,cx+s*.55,y+s*.18],0,180,fill=accent2,width=max(5,int(s*.07)))
        d.polygon([(cx-s*.75,cy+s*.55),(cx+s*.55,cy+s*.05),(cx+s*.72,cy+s*.18),(cx-s*.5,cy+s*.72)],fill=accent)
        d.line([(cx-s*.62,cy+s*.55),(cx+s*.58,cy+s*.1)],fill=(240,90,60),width=max(5,int(s*.07)))
        d.ellipse([cx-s*.12,cy-s*.62,cx+s*.16,cy-s*.34],fill=(255,220,190))
        d.arc([cx-s*.14,cy-s*.66,cx+s*.18,cy-s*.34],180,360,fill=(60,40,30),width=max(8,int(s*.13)))
        d.line([(cx+s*.02,cy-s*.36),(cx-s*.05,cy+s*.08)],fill=(240,90,60),width=max(13,int(s*.17)))
        d.line([(cx,cy-s*.22),(cx-s*.62,cy-s*.42)],fill=(240,90,60),width=max(10,int(s*.13)))
        d.line([(cx,cy-s*.22),(cx+s*.6,cy-s*.34)],fill=(240,90,60),width=max(10,int(s*.13)))
        d.line([(cx-s*.05,cy+s*.08),(cx-s*.34,cy+s*.46)],fill=(40,60,90),width=max(11,int(s*.14)))
        d.line([(cx-s*.05,cy+s*.08),(cx+s*.3,cy+s*.3)],fill=(40,60,90),width=max(11,int(s*.14)))
        for dx,dy in [(-.85,-.75),(.72,-.85),(1.0,-.3)]:
            d.polygon(star_pts(cx+dx*s,cy+dy*s,s*.1),fill=(255,255,220))
    elif kind == "fishing":
        d.ellipse([cx+s*.25,cy-s*1.15,cx+s*1.05,cy-s*.35],fill=(255,190,80))
        d.ellipse([cx+s*.38,cy-s*1.02,cx+s*.92,cy-s*.48],fill=(255,220,130))
        for i in range(3):
            y=cy+s*.45+i*s*.3
            d.arc([cx-s*1.1,y-s*.2,cx-s*.3,y+s*.2],0,180,fill=(140,225,255),width=max(6,int(s*.08)))
            d.arc([cx-s*.3,y-s*.2,cx+s*.5,y+s*.2],0,180,fill=(140,225,255),width=max(6,int(s*.08)))
            d.arc([cx+s*.5,y-s*.2,cx+s*1.15,y+s*.2],0,180,fill=(190,240,255),width=max(6,int(s*.08)))
        for i in range(5):
            x=cx-s*.95+i*s*.28
            d.rectangle([x,cy+s*.32,x+s*.2,cy+s*.48],fill=(150,100,60))
        d.rectangle([cx-s*1.0,cy+s*.48,cx+s*.35,cy+s*1.05],fill=(120,80,48))
        d.line([(cx-s*.72,cy+s*.34),(cx+s*.72,cy-s*1.02)],fill=(90,60,40),width=max(8,int(s*.1)))
        d.line([(cx+s*.72,cy-s*1.02),(cx+s*.72,cy+s*.28)],fill=(255,255,255),width=max(3,int(s*.035)))
        d.ellipse([cx+s*.64,cy+s*.2,cx+s*.8,cy+s*.36],fill=(240,70,60))
        d.ellipse([cx-s*.95,cy-s*.28,cx-s*.67,cy],fill=(255,220,190))
        d.arc([cx-s*.97,cy-s*.34,cx-s*.65,cy-s*.02],180,360,fill=accent2,width=max(9,int(s*.15)))
        d.rectangle([cx-s*1.02,cy-s*.2,cx-s*.6,cy-s*.12],fill=accent2)
        d.line([(cx-s*.8,cy),(cx-s*.76,cy+s*.38)],fill=(50,130,90),width=max(14,int(s*.18)))
        d.line([(cx-s*.78,cy+s*.12),(cx-s*.35,cy+s*.05)],fill=(50,130,90),width=max(10,int(s*.13)))
        d.ellipse([cx+s*.15,cy+s*.72,cx+s*.85,cy+s*1.05],fill=accent)
        d.polygon([(cx+s*.78,cy+s*.88),(cx+s*1.08,cy+s*.66),(cx+s*1.08,cy+s*1.1)],fill=(240,140,60))
        d.ellipse([cx+s*.3,cy+s*.8,cx+s*.44,cy+s*.94],fill=(30,40,60))
        d.arc([cx+s*.45,cy+s*.68,cx+s*.75,cy+s*1.08],300,60,fill=(240,140,60),width=max(4,int(s*.06)))
    elif kind == "darts":
        for r,col in [(1.02,(30,30,36)),(.86,(245,235,215)),(.68,(35,35,42)),(.5,(245,235,215)),(.34,(220,55,60)),(.17,(45,160,90))]:
            d.ellipse([cx-r*s,cy-r*s,cx+r*s,cy+r*s],fill=col)
        for a in range(0,360,30):
            import math as _m
            d.line([(cx+_m.cos(_m.radians(a))*s*.2,cy+_m.sin(_m.radians(a))*s*.2),(cx+_m.cos(_m.radians(a))*s*1.0,cy+_m.sin(_m.radians(a))*s*1.0)],fill=(120,110,95),width=2)
        d.ellipse([cx-s*.09,cy-s*.09,cx+s*.09,cy+s*.09],fill=(240,70,60))
        for (x1,y1,x2,y2,col) in [(-1.05,-1.0,-.18,-.2,accent),(1.02,-.85,.28,-.3,accent2),(.95,.85,.22,.32,(120,200,255))]:
            d.line([(cx+x1*s,cy+y1*s),(cx+x2*s,cy+y2*s)],fill=(200,205,215),width=max(6,int(s*.08)))
            d.polygon([(cx+x1*s,cy+y1*s),(cx+(x1+.34)*s,cy+(y1+.06)*s),(cx+(x1+.1)*s,cy+(y1+.3)*s)],fill=col)
            d.polygon([(cx+x1*s,cy+y1*s),(cx+(x1+.06)*s,cy+(y1+.34)*s),(cx+(x1+.3)*s,cy+(y1+.1)*s)],fill=col)
        d.text((cx,cy-s*1.22),"20",font=font(int(s*.3)),fill=(255,255,255),anchor="mm")
    elif kind == "skate":
        d.polygon([(cx-s*1.1,cy+s*1.0),(cx-s*.35,cy+s*.25),(cx+s*.55,cy+s*.25),(cx+s*1.1,cy+s*1.0)],fill=(120,125,150))
        d.polygon([(cx-s*.35,cy+s*.25),(cx+s*.55,cy+s*.25),(cx+s*.55,cy+s*1.0),(cx-s*.35,cy+s*1.0)],fill=(100,105,132))
        d.line([(cx-s*1.05,cy+s*.95),(cx+s*1.05,cy+s*.95)],fill=accent,width=max(6,int(s*.08)))
        d.line([(cx-s*.95,cy+s*.12),(cx+s*.95,cy+s*.12)],fill=(200,205,220),width=max(8,int(s*.1)))
        for x in (-.8,-.25,.3,.85):
            d.line([(cx+x*s,cy+s*.12),(cx+x*s,cy+s*.48)],fill=(160,165,185),width=max(6,int(s*.08)))
        d.polygon([(cx-s*.78,cy-s*.18),(cx+s*.62,cy-s*.42),(cx+s*.78,cy-s*.3),(cx-s*.6,cy-s*.02)],fill=accent)
        d.line([(cx-s*.7,cy-s*.16),(cx+s*.66,cy-s*.38)],fill=(240,90,60),width=max(5,int(s*.07)))
        for dx,dy in [(-.5,-.02),(.45,-.26)]:
            d.ellipse([cx+dx*s-s*.13,cy+dy*s-s*.13,cx+dx*s+s*.13,cy+dy*s+s*.13],fill=(250,250,255))
            d.ellipse([cx+dx*s-s*.05,cy+dy*s-s*.05,cx+dx*s+s*.05,cy+dy*s+s*.05],fill=(60,60,75))
        d.ellipse([cx-s*.2,cy-s*1.12,cx+s*.1,cy-s*.82],fill=(255,220,190))
        d.arc([cx-s*.22,cy-s*1.16,cx+s*.12,cy-s*.84],180,360,fill=(240,70,60),width=max(10,int(s*.16)))
        d.line([(cx-s*.05,cy-s*.84),(cx-s*.12,cy-s*.42)],fill=(50,170,120),width=max(14,int(s*.18)))
        d.line([(cx-s*.08,cy-s*.72),(cx-s*.72,cy-s*.92)],fill=(50,170,120),width=max(10,int(s*.13)))
        d.line([(cx-s*.08,cy-s*.72),(cx+s*.58,cy-s*.88)],fill=(50,170,120),width=max(10,int(s*.13)))
        d.line([(cx-s*.12,cy-s*.42),(cx-s*.48,cy-s*.14)],fill=(45,50,80),width=max(11,int(s*.14)))
        d.line([(cx-s*.12,cy-s*.42),(cx+s*.34,cy-s*.3)],fill=(45,50,80),width=max(11,int(s*.14)))
        for dx,dy in [(-.95,-.55),(1.0,-.7),(.85,.55)]:
            d.polygon(star_pts(cx+dx*s,cy+dy*s,s*.11),fill=accent2)
    elif kind == "bmx":
        d.arc([cx-s*1.3,cy-s*.1,cx-s*.1,cy+s*1.15],180,360,fill=(170,110,65),width=max(16,int(s*.3)))
        d.arc([cx-s*.25,cy+s*.25,cx+s*1.25,cy+s*1.35],180,360,fill=(190,130,80),width=max(16,int(s*.3)))
        d.ellipse([cx-s*1.15,cy-s*1.15,cx-s*.55,cy-s*.55],fill=(255,205,90))
        for wx in (-.55,.62):
            d.ellipse([cx+wx*s-s*.34,cy+s*.18,cx+wx*s+s*.34,cy+s*.86],outline=(40,42,52),width=max(9,int(s*.12)))
            d.ellipse([cx+wx*s-s*.07,cy+s*.45,cx+wx*s+s*.07,cy+s*.59],fill=(200,205,215))
            for a in (0,60,120):
                import math as _m
                d.line([(cx+wx*s-_m.cos(_m.radians(a))*s*.3,cy+s*.52-_m.sin(_m.radians(a))*s*.3),(cx+wx*s+_m.cos(_m.radians(a))*s*.3,cy+s*.52+_m.sin(_m.radians(a))*s*.3)],fill=(170,175,190),width=3)
        d.line([(cx-s*.55,cy+s*.52),(cx-s*.05,cy+s*.05),(cx+s*.62,cy+s*.52)],fill=accent,width=max(9,int(s*.12)),joint="curve")
        d.line([(cx-s*.05,cy+s*.05),(cx+s*.05,cy+s*.52)],fill=accent,width=max(8,int(s*.1)))
        d.line([(cx-s*.22,cy-s*.08),(cx+s*.12,cy-s*.08)],fill=(40,42,52),width=max(8,int(s*.1)))
        d.line([(cx+s*.5,cy+s*.18),(cx+s*.72,cy-s*.28)],fill=(200,205,215),width=max(8,int(s*.1)))
        d.line([(cx+s*.55,cy-s*.3),(cx+s*.9,cy-s*.3)],fill=(40,42,52),width=max(8,int(s*.1)))
        d.ellipse([cx-s*.18,cy-s*1.05,cx+s*.14,cy-s*.73],fill=(255,220,190))
        d.arc([cx-s*.2,cy-s*1.1,cx+s*.16,cy-s*.74],180,360,fill=(240,70,60),width=max(11,int(s*.17)))
        d.line([(cx-s*.02,cy-s*.75),(cx+s*.18,cy-s*.3)],fill=(60,160,220),width=max(14,int(s*.18)))
        d.line([(cx+s*.1,cy-s*.58),(cx+s*.68,cy-s*.3)],fill=(60,160,220),width=max(10,int(s*.13)))
        d.line([(cx+s*.18,cy-s*.3),(cx-s*.08,cy+s*.08)],fill=(45,50,80),width=max(11,int(s*.14)))
        d.line([(cx+s*.18,cy-s*.3),(cx+s*.34,cy+s*.22)],fill=(45,50,80),width=max(11,int(s*.14)))
    elif kind == "fencing":
        d.rectangle([cx-s*1.1,cy+s*.78,cx+s*1.1,cy+s*.95],fill=(90,140,90))
        d.line([(cx-s*1.1,cy+s*.86),(cx+s*1.1,cy+s*.86)],fill=(255,255,255),width=3)
        for (ox,col,flip) in [(-.62,accent,1),(.62,accent2,-1)]:
            x=cx+ox*s
            d.ellipse([x-s*.17,cy-s*1.02,x+s*.17,cy-s*.68],fill=(235,238,245))
            for i in range(-2,3):
                d.line([(x+i*s*.07,cy-s*.98),(x+i*s*.07,cy-s*.72)],fill=(90,95,115),width=3)
            d.line([(x,cy-s*.68),(x-flip*s*.08,cy-s*.05)],fill=col,width=max(15,int(s*.2)))
            d.line([(x-flip*s*.04,cy-s*.5),(x+flip*s*.42,cy-s*.42)],fill=col,width=max(10,int(s*.13)))
            d.line([(x-flip*s*.08,cy-s*.05),(x-flip*s*.42,cy+s*.72)],fill=(240,242,248),width=max(11,int(s*.14)))
            d.line([(x-flip*s*.08,cy-s*.05),(x+flip*s*.34,cy+s*.45)],fill=(240,242,248),width=max(11,int(s*.14)))
            d.line([(x+flip*s*.34,cy+s*.45),(x+flip*s*.34,cy+s*.78)],fill=(240,242,248),width=max(11,int(s*.14)))
            d.ellipse([x+flip*s*.36-s*.11,cy-s*.53,x+flip*s*.36+s*.11,cy-s*.31],fill=(200,205,220))
            d.line([(x+flip*s*.44,cy-s*.44),(x+flip*s*1.05,cy-s*.78)],fill=(220,226,238),width=max(5,int(s*.06)))
        d.polygon(star_pts(cx,cy-s*.95,s*.16),fill=(255,240,170))
        d.text((cx,cy+s*1.18),"EN GARDE",font=font(int(s*.26)),fill=(255,255,255),anchor="mm")
    elif kind == "marathon":
        d.ellipse([cx+s*.3,cy-s*1.2,cx+s*1.1,cy-s*.4],fill=(255,200,90))
        d.polygon([(cx-s*1.1,cy+s*1.05),(cx-s*.18,cy+s*.1),(cx+s*.3,cy+s*.1),(cx+s*1.1,cy+s*1.05)],fill=(70,72,84))
        for i in range(4):
            y=cy+s*(.3+i*.2); w=s*(.05+i*.035)
            d.polygon([(cx+w*.4,y),(cx+w*1.6,y),(cx+w*2.0,y+s*.12),(cx+w*.8,y+s*.12)],fill=(255,255,255))
        d.polygon([(cx-s*1.1,cy+s*1.05),(cx-s*.18,cy+s*.1),(cx-s*.34,cy+s*.1),(cx-s*1.1,cy+s*.75)],fill=(90,190,110))
        d.polygon([(cx+s*1.1,cy+s*1.05),(cx+s*.3,cy+s*.1),(cx+s*.46,cy+s*.1),(cx+s*1.1,cy+s*.75)],fill=(90,190,110))
        d.ellipse([cx-s*.62,cy-s*.72,cx-s*.3,cy-s*.4],fill=(255,220,190))
        d.arc([cx-s*.64,cy-s*.76,cx-s*.28,cy-s*.44],180,360,fill=(60,40,30),width=max(9,int(s*.14)))
        d.line([(cx-s*.46,cy-s*.42),(cx-s*.3,cy+s*.05)],fill=accent,width=max(15,int(s*.2)))
        d.text((cx-s*.4,cy-s*.12),"7",font=font(int(s*.3)),fill=(255,255,255),anchor="mm")
        d.line([(cx-s*.42,cy-s*.3),(cx-s*.85,cy-s*.02)],fill=accent,width=max(10,int(s*.13)))
        d.line([(cx-s*.42,cy-s*.3),(cx+s*.02,cy-s*.12)],fill=accent,width=max(10,int(s*.13)))
        d.line([(cx-s*.3,cy+s*.05),(cx-s*.72,cy+s*.42)],fill=(45,50,80),width=max(11,int(s*.14)))
        d.line([(cx-s*.72,cy+s*.42),(cx-s*.5,cy+s*.82)],fill=(45,50,80),width=max(11,int(s*.14)))
        d.line([(cx-s*.3,cy+s*.05),(cx+s*.18,cy+s*.3)],fill=(45,50,80),width=max(11,int(s*.14)))
        d.line([(cx+s*.18,cy+s*.3),(cx+s*.12,cy+s*.74)],fill=(45,50,80),width=max(11,int(s*.14)))
        d.line([(cx-s*.62,cy+s*.86),(cx-s*.34,cy+s*.86)],fill=(240,70,60),width=max(9,int(s*.12)))
        d.line([(cx+s*.0,cy+s*.78),(cx+s*.28,cy+s*.78)],fill=(240,70,60),width=max(9,int(s*.12)))
        d.rectangle([cx+s*.62,cy-s*.15,cx+s*.78,cy+s*.55],fill=(120,200,255))
        d.polygon([(cx+s*.62,cy-s*.15),(cx+s*.7,cy-s*.32),(cx+s*.78,cy-s*.15)],fill=(80,160,230))
    elif kind == "rowing":
        for i in range(4):
            y=cy+s*.35+i*s*.24
            d.arc([cx-s*1.1,y-s*.16,cx-s*.3,y+s*.16],0,180,fill=(160,230,255),width=max(5,int(s*.07)))
            d.arc([cx-s*.3,y-s*.16,cx+s*.5,y+s*.16],0,180,fill=(160,230,255),width=max(5,int(s*.07)))
            d.arc([cx+s*.5,y-s*.16,cx+s*1.15,y+s*.16],0,180,fill=(210,245,255),width=max(5,int(s*.07)))
        for bx in (-.95,0,.95):
            d.ellipse([cx+bx*s-s*.09,cy+s*.18,cx+bx*s+s*.09,cy+s*.36],fill=(240,80,60))
        d.polygon([(cx-s*1.05,cy+s*.28),(cx+s*1.05,cy+s*.28),(cx+s*.78,cy+s*.52),(cx-s*.78,cy+s*.52)],fill=(240,245,250))
        d.polygon([(cx-s*1.05,cy+s*.28),(cx+s*1.05,cy+s*.28),(cx+s*.95,cy+s*.4),(cx-s*.95,cy+s*.4)],fill=accent)
        for ox in (-.45,.05,.55):
            x=cx+ox*s
            d.ellipse([x-s*.13,cy-s*.62,x+s*.13,cy-s*.36],fill=(255,220,190))
            d.arc([x-s*.15,cy-s*.66,x+s*.15,cy-s*.4],180,360,fill=(50,90,160),width=max(8,int(s*.12)))
            d.line([(x,cy-s*.38),(x-s*.06,cy+s*.24)],fill=(50,90,160),width=max(13,int(s*.17)))
            d.line([(x-s*.02,cy-s*.2),(x+s*.34,cy+s*.02)],fill=(50,90,160),width=max(9,int(s*.12)))
            d.line([(x+s*.3,cy-s*.02),(x+s*.62,cy+s*.72)],fill=(170,120,70),width=max(7,int(s*.09)))
            d.polygon([(x+s*.56,cy+s*.62),(x+s*.74,cy+s*.62),(x+s*.68,cy+s*.92),(x+s*.5,cy+s*.92)],fill=(240,245,250))
        d.line([(cx-s*1.0,cy-s*.85),(cx-s*.55,cy-s*.85)],fill=(255,255,255),width=max(5,int(s*.06)))
        d.line([(cx-s*.9,cy-s*.65),(cx-s*.6,cy-s*.65)],fill=(255,255,255),width=max(5,int(s*.06)))
    elif kind == "weightlifting":
        d.rectangle([cx-s*1.05,cy+s*.82,cx+s*1.05,cy+s*1.0],fill=(150,100,60))
        d.line([(cx-s*1.05,cy+s*.82),(cx+s*1.05,cy+s*.82)],fill=(190,140,90),width=max(5,int(s*.07)))
        d.line([(cx-s*1.02,cy-s*.72),(cx+s*1.02,cy-s*.72)],fill=(200,205,220),width=max(9,int(s*.12)))
        for dx,r,col in [(-.88,.34,(220,60,60)),(-.68,.28,(60,110,220)),(.68,.28,(60,110,220)),(.88,.34,(220,60,60))]:
            d.ellipse([cx+dx*s-r*s,cy-s*.72-r*s,cx+dx*s+r*s,cy-s*.72+r*s],fill=col)
            d.ellipse([cx+dx*s-r*s*.45,cy-s*.72-r*s*.45,cx+dx*s+r*s*.45,cy-s*.72+r*s*.45],fill=(40,42,55))
        d.ellipse([cx-s*.16,cy-s*.42,cx+s*.16,cy-s*.1],fill=(255,220,190))
        d.arc([cx-s*.18,cy-s*.46,cx+s*.18,cy-s*.14],180,360,fill=(60,40,30),width=max(9,int(s*.14)))
        d.line([(cx,cy-s*.12),(cx,cy+s*.34)],fill=accent2,width=max(17,int(s*.22)))
        d.line([(cx-s*.05,cy-s*.05),(cx-s*.42,cy-s*.68)],fill=accent2,width=max(11,int(s*.14)))
        d.line([(cx+s*.05,cy-s*.05),(cx+s*.42,cy-s*.68)],fill=accent2,width=max(11,int(s*.14)))
        d.line([(cx,cy+s*.34),(cx-s*.34,cy+s*.8)],fill=(45,50,80),width=max(12,int(s*.15)))
        d.line([(cx,cy+s*.34),(cx+s*.34,cy+s*.8)],fill=(45,50,80),width=max(12,int(s*.15)))
        d.line([(cx-s*.46,cy+s*.84),(cx-s*.2,cy+s*.84)],fill=(240,70,60),width=max(9,int(s*.12)))
        d.line([(cx+s*.2,cy+s*.84),(cx+s*.46,cy+s*.84)],fill=(240,70,60),width=max(9,int(s*.12)))
        for dx,dy in [(-.55,-1.05),(.55,-1.05),(0,-1.22)]:
            d.polygon(star_pts(cx+dx*s,cy+dy*s,s*.1),fill=accent)
    elif kind == "volleyball":
        d.ellipse([cx-s*1.15,cy-s*1.2,cx-s*.45,cy-s*.5],fill=(255,215,90))
        d.polygon([(cx-s*1.15,cy+s*1.05),(cx+s*1.15,cy+s*1.05),(cx+s*1.15,cy+s*.55),(cx-s*1.15,cy+s*.55)],fill=(250,222,160))
        d.rectangle([cx-s*.95,cy-s*.55,cx+s*.95,cy+s*.35],outline=(255,255,255),width=max(4,int(s*.05)))
        for i in range(-4,5):
            d.line([(cx+i*s*.21,cy-s*.55),(cx+i*s*.21,cy+s*.35)],fill=(255,255,255),width=2)
        for i in range(4):
            d.line([(cx-s*.95,cy-s*.32+i*s*.22),(cx+s*.95,cy-s*.32+i*s*.22)],fill=(255,255,255),width=2)
        d.line([(cx-s*.95,cy-s*.58),(cx+s*.95,cy-s*.58)],fill=(240,245,250),width=max(8,int(s*.1)))
        d.line([(cx-s*.98,cy-s*.6),(cx-s*.98,cy+s*.85)],fill=(90,95,115),width=max(8,int(s*.1)))
        d.line([(cx+s*.98,cy-s*.6),(cx+s*.98,cy+s*.85)],fill=(90,95,115),width=max(8,int(s*.1)))
        d.ellipse([cx-s*.42,cy-s*1.18,cx+s*.28,cy-s*.48],fill=(255,255,255))
        d.arc([cx-s*.42,cy-s*1.18,cx+s*.28,cy-s*.48],0,360,fill=(200,205,220),width=max(3,int(s*.04)))
        d.arc([cx-s*.7,cy-s*1.18,cx+s*.05,cy-s*.48],270,90,fill=accent,width=max(9,int(s*.12)))
        d.arc([cx-s*.2,cy-s*1.18,cx+s*.55,cy-s*.48],90,270,fill=(60,140,230),width=max(9,int(s*.12)))
        d.line([(cx-s*.42,cy-s*.83),(cx+s*.28,cy-s*.83)],fill=(255,205,70),width=max(8,int(s*.1)))
        for (ox,col,flip) in [(-.58,accent,1),(.58,(60,140,230),-1)]:
            x=cx+ox*s
            d.ellipse([x-s*.14,cy-s*.28,x+s*.14,cy],fill=(255,220,190))
            d.arc([x-s*.16,cy-s*.32,x+s*.16,cy-s*.04],180,360,fill=(60,40,30),width=max(8,int(s*.12)))
            d.line([(x,cy),(x,cy+s*.42)],fill=col,width=max(14,int(s*.18)))
            d.line([(x,cy+s*.12),(x+flip*s*.34,cy-s*.3)],fill=col,width=max(10,int(s*.13)))
            d.line([(x,cy+s*.12),(x-flip*s*.3,cy+s*.32)],fill=col,width=max(10,int(s*.13)))
            d.line([(x,cy+s*.42),(x-s*.26,cy+s*.88)],fill=(45,50,80),width=max(11,int(s*.14)))
            d.line([(x,cy+s*.42),(x+s*.3,cy+s*.82)],fill=(45,50,80),width=max(11,int(s*.14)))
    elif kind == "nonogram":
        for r in range(4):
            for c in range(4):
                x0=cx-s*.8+c*s*.4; y0=cy-s*.8+r*s*.4
                fill=accent if (r,c) in [(0,1),(0,2),(1,0),(1,1),(1,2),(1,3),(2,1),(2,2),(3,1),(3,2)] else (40,36,70)
                d.rectangle([x0+2,y0+2,x0+s*.4-2,y0+s*.4-2],fill=fill)
        for i in range(4):
            d.ellipse([cx-s*.95,cy-s*.68+i*s*.4,cx-s*.85,cy-s*.58+i*s*.4],fill=accent2)
            d.ellipse([cx-s*.68+i*s*.4,cy-s*1.0,cx-s*.58+i*s*.4,cy-s*.9],fill=accent2)
        d.ellipse([cx-s*.18,cy-s*.18,cx+s*.18,cy+s*.18],fill=(255,244,200))
    elif kind == "sudoku":
        for r in range(3):
            for c in range(3):
                x0=cx-s*.85+c*s*.57; y0=cy-s*.85+r*s*.57
                d.rounded_rectangle([x0+3,y0+3,x0+s*.57-3,y0+s*.57-3],max(2,int(s*.08)),fill=(46,110,62) if (r+c)%2==0 else (36,92,52))
        for (r,c) in [(0,0),(0,2),(1,1),(2,0),(2,2)]:
            x=cx-s*.85+c*s*.57+s*.285; y=cy-s*.85+r*s*.57+s*.285
            d.ellipse([x-s*.13,y-s*.13,x+s*.13,y+s*.13],fill=accent)
        d.line([(cx-s*.85,cy-s*.28),(cx+s*.86,cy-s*.28)],fill=(255,255,255),width=max(3,int(s*.05)))
        d.line([(cx-s*.85,cy+s*.29),(cx+s*.86,cy+s*.29)],fill=(255,255,255),width=max(3,int(s*.05)))
        for dx in (-1.05,1.05):
            d.polygon([(cx+dx*s,cy+s*.9),(cx+dx*s-s*.12,cy+s*.55),(cx+dx*s+s*.12,cy+s*.55)],fill=accent2)
    elif kind == "firefly":
        for (dx,dy,r) in [(-.6,-.5,.16),(.1,-.75,.2),(.65,-.35,.15),(-.35,.05,.22),(.45,.25,.18),(-.7,.55,.14),(0,.6,.16),(.75,.7,.13)]:
            d.ellipse([cx+dx*s-r*s*1.6,cy+dy*s-r*s*1.6,cx+dx*s+r*s*1.6,cy+dy*s+r*s*1.6],fill=(90,90,40))
            d.ellipse([cx+dx*s-r*s,cy+dy*s-r*s,cx+dx*s+r*s,cy+dy*s+r*s],fill=accent)
            d.ellipse([cx+dx*s-r*s*.35,cy+dy*s-r*s*.35,cx+dx*s+r*s*.35,cy+dy*s+r*s*.35],fill=(255,255,230))
        d.line([(cx+s*.35,cy+s*.95),(cx+s*.35,cy+s*.1)],fill=(240,240,240),width=max(4,int(s*.07)))
        d.polygon([(cx+s*.35,cy+s*.08),(cx+s*.95,cy+s*.3),(cx+s*.35,cy+s*.52)],fill=(240,70,60))
        for i in range(7):
            x=cx-s*1.05+i*s*.32
            d.line([(x,cy+s*1.05),(x+s*.08,cy+s*.72)],fill=(70,180,100),width=max(3,int(s*.05)))
    elif kind == "fresco":
        cols=[(240,90,80),(255,180,70),(90,200,120),(80,170,240),(190,120,240)]
        import random as _r
        rng=_r.Random(7)
        for r in range(5):
            for c in range(5):
                x0=cx-s*.9+c*s*.36; y0=cy-s*.9+r*s*.36
                col=cols[0] if (r+c)<2 else cols[rng.randrange(5)]
                d.rectangle([x0+2,y0+2,x0+s*.36-2,y0+s*.36-2],fill=col)
        d.rectangle([cx-s*.94,cy-s*.94,cx+s*.94,cy+s*.94],outline=(255,240,210),width=max(4,int(s*.06)))
        d.ellipse([cx-s*.2,cy-s*.2,cx+s*.2,cy+s*.2],outline=(255,255,255),width=max(3,int(s*.05)))
    elif kind == "skyline":
        pts=[(cx-s*1.05,cy+s*.85),(cx-s*1.05,cy-s*.1),(cx-s*.55,cy-s*.1),(cx-s*.55,cy-s*.65),(cx-s*.1,cy-s*.65),(cx-s*.1,cy+s*.1),(cx+s*.35,cy+s*.1),(cx+s*.35,cy-s*.9),(cx+s*.8,cy-s*.9),(cx+s*.8,cy-s*.3),(cx+s*1.05,cy-s*.3),(cx+s*1.05,cy+s*.85)]
        d.line(pts,fill=accent,width=max(6,int(s*.1)),joint="curve")
        for (dx,dy) in [(-.8,.3),(-.32,-.35),(.57,-.6),(.57,-.05),(.92,.35),(-.8,-.45)]:
            d.rectangle([cx+dx*s-s*.09,cy+dy*s-s*.12,cx+dx*s+s*.09,cy+dy*s+s*.12],fill=(255,240,170))
        d.ellipse([cx+s*.55,cy-s*1.25,cx+s*.95,cy-s*.85],fill=(250,246,220))
        d.ellipse([cx+s*.68,cy-s*1.28,cx+s*1.02,cy-s*.9],fill=(30,34,80))
        for (dx,dy) in [(-.9,-.9),(-.4,-1.05),(.1,-.95)]:
            d.polygon(star_pts(cx+dx*s,cy+dy*s,s*.11),fill=accent2)
    elif kind == "tetromino":
        shapes=[([(0,0),(1,0),(2,0),(1,1)],(240,90,80),-.95,-.95),([(0,0),(0,1),(0,2),(1,2)],(80,170,240),.25,-.95),([(0,0),(1,0),(0,1),(1,1)],(255,200,70),-.95,.25),([(0,1),(1,1),(1,0),(2,0)],(120,220,140),.1,.35)]
        cell=s*.42
        for cells,col,ox,oy in shapes:
            for (gx,gy) in cells:
                x0=cx+ox*s+gx*cell; y0=cy+oy*s+gy*cell
                d.rectangle([x0+2,y0+2,x0+cell-2,y0+cell-2],fill=col)
                d.ellipse([x0+cell*.38,y0+cell*.38,x0+cell*.62,y0+cell*.62],fill=(255,240,200))
    elif kind == "tangram":
        d.polygon([(cx-s*.9,cy+s*.8),(cx-s*.9,cy-s*.9),(cx+s*.8,cy+s*.8)],fill=(240,100,90))
        d.polygon([(cx-s*.9,cy-s*.9),(cx+s*.8,cy-s*.9),(cx+s*.8,cy+s*.8)],fill=(90,180,240))
        d.polygon([(cx-s*.45,cy+s*.35),(cx,cy-s*.1),(cx+s*.35,cy+s*.35),(cx-s*.1,cy+s*.8)],fill=(255,205,80))
        d.polygon([(cx+s*.8,cy-s*.9),(cx+s*1.05,cy-s*.65),(cx+s*.8,cy-s*.4)],fill=(140,230,160))
        d.ellipse([cx+s*.62,cy-s*1.12,cx+s*1.02,cy-s*.72],fill=(255,220,190))
        d.polygon([(cx+s*.66,cy-s*1.05),(cx+s*.72,cy-s*1.32),(cx+s*.84,cy-s*1.1)],fill=(255,170,90))
        d.polygon([(cx+s*.86,cy-s*1.1),(cx+s*.98,cy-s*1.32),(cx+s*1.0,cy-s*1.02)],fill=(255,170,90))
        d.ellipse([cx+s*.74,cy-s*.98,cx+s*.82,cy-s*.9],fill=(40,40,50))
        d.ellipse([cx+s*.9,cy-s*.98,cx+s*.98,cy-s*.9],fill=(40,40,50))
    elif kind == "jigsaw":
        cols=[(120,200,245),(90,180,235),(255,214,110),(70,160,220),(40,120,190),(255,140,110)]
        for r in range(3):
            for c in range(3):
                x0=cx-s*.9+c*s*.6; y0=cy-s*.9+r*s*.6
                d.rounded_rectangle([x0+3,y0+3,x0+s*.6-3,y0+s*.6-3],max(2,int(s*.1)),fill=cols[(r*3+c)%6])
                d.ellipse([x0+s*.22,y0-6,x0+s*.38,y0+10],fill=(30,70,110))
        d.ellipse([cx+s*.35,cy-s*.85,cx+s*.8,cy-s*.4],fill=(255,240,170))
        d.polygon([(cx-s*.55,cy+s*.55),(cx+s*.15,cy+s*.55),(cx-s*.05,cy+s*.85),(cx-s*.4,cy+s*.85)],fill=(150,90,50))
        d.polygon([(cx-s*.22,cy+s*.52),(cx-s*.22,cy-s*.05),(cx+s*.18,cy+s*.52)],fill=(255,255,255))
        d.line([(cx-s*.22,cy+s*.55),(cx-s*.22,cy-s*.1)],fill=(90,60,40),width=max(4,int(s*.06)))
    elif kind == "spotdiff":
        for side in (-1,1):
            ox=cx+side*s*.55
            d.rounded_rectangle([ox-s*.48,cy-s*.85,ox+s*.48,cy+s*.85],max(2,int(s*.12)),fill=(250,240,225))
            d.polygon([(ox-s*.4,cy-s*.25),(ox,cy-s*.7),(ox+s*.4,cy-s*.25)],fill=(220,90,70))
            d.rectangle([ox-s*.32,cy-s*.25,ox+s*.32,cy+s*.45],fill=(255,220,170))
            d.rectangle([ox-s*.12,cy+s*.05,ox+s*.12,cy+s*.45],fill=(140,90,55))
            d.ellipse([ox+s*.18,cy-s*.62,ox+s*.42,cy-s*.38],fill=(255,214,90) if side<0 else (255,130,170))
            d.ellipse([ox-s*.38,cy+s*.5,ox-s*.14,cy+s*.74],fill=(90,190,110))
            if side<0:
                d.polygon(star_pts(ox+s*.3,cy+s*.62,s*.14),fill=(255,190,60))
        d.ellipse([cx+s*.62,cy+s*.42,cx+s*1.12,cy+s*.92],outline=accent,width=max(6,int(s*.1)))
        d.line([(cx+s*1.05,cy+s*.85),(cx+s*1.3,cy+s*1.1)],fill=accent,width=max(8,int(s*.13)))
    elif kind == "hiddenobj":
        for i in range(3):
            y=cy-s*.55+i*s*.55
            d.rectangle([cx-s*1.05,y+s*.28,cx+s*1.05,y+s*.36],fill=(150,95,55))
        items=[(-.8,-.72,(240,80,70)),(-.35,-.75,(255,180,60)),(.15,-.7,(120,220,140)),(.65,-.74,(90,180,240)),(-.65,-.18,(190,120,240)),(-.1,-.2,(255,120,170)),(.45,-.16,(255,220,90)),(.85,-.2,(240,100,80)),(-.8,.38,(90,210,200)),(-.25,.36,(255,160,80)),(.3,.4,(150,230,120)),(.8,.36,(255,200,110))]
        for (dx,dy,col) in items:
            d.ellipse([cx+dx*s-s*.16,cy+dy*s-s*.16,cx+dx*s+s*.16,cy+dy*s+s*.16],fill=col)
            d.ellipse([cx+dx*s-s*.06,cy+dy*s-s*.2,cx+dx*s+s*.06,cy+dy*s-s*.1],fill=(90,170,90))
        d.ellipse([cx+s*.02,cy-s*.42,cx+s*.52,cy+s*.08],outline=accent,width=max(6,int(s*.1)))
        d.line([(cx+s*.44,cy),(cx+s*.72,cy+s*.28)],fill=accent,width=max(8,int(s*.13)))
    elif kind == "pianokeys":
        for i in range(7):
            x0=cx-s*.91+i*s*.26
            fill=accent if i in (1,4) else (250,248,242)
            d.rounded_rectangle([x0+s*.015,cy-s*.55,x0+s*.26-s*.015,cy+s*.85],int(s*.05),fill=fill)
        for i in (0,1,3,4,5):
            x=cx-s*.91+(i+1)*s*.26
            d.rounded_rectangle([x-s*.09,cy-s*.55,x+s*.09,cy+s*.28],int(s*.03),fill=(28,24,40))
        for (dx,dy) in [(-.62,-.92),(.05,-1.05),(.68,-.9)]:
            d.ellipse([cx+dx*s-s*.13,cy+dy*s-s*.1,cx+dx*s+s*.13,cy+dy*s+s*.1],fill=accent2)
            d.line([(cx+dx*s+s*.12,cy+dy*s),(cx+dx*s+s*.12,cy+dy*s-s*.42)],fill=accent2,width=max(4,int(s*.06)))
            d.polygon([(cx+dx*s+s*.12,cy+dy*s-s*.42),(cx+dx*s+s*.34,cy+dy*s-s*.3),(cx+dx*s+s*.12,cy+dy*s-s*.18)],fill=accent2)
    elif kind == "anagram":
        d.ellipse([cx-s*.82,cy-s*.82,cx+s*.82,cy+s*.82],fill=(70,190,220))
        d.ellipse([cx-s*.6,cy-s*.55,cx-s*.05,cy-s*.05],fill=(95,220,140))
        d.ellipse([cx+s*.1,cy+s*.12,cx+s*.62,cy+s*.58],fill=(95,220,140))
        d.arc([cx-s*.82,cy-s*.82,cx+s*.82,cy+s*.82],0,360,fill=(240,250,255),width=max(3,int(s*.04)))
        for (ch,dx,dy,col) in [("A",-.72,.62,accent),("T",0,.82,accent2),("S",.72,.6,(255,150,110))]:
            x,y,t=cx+dx*s,cy+dy*s,s*.52
            d.rounded_rectangle([x-t/2,y-t/2,x+t/2,y+t/2],int(t*.18),fill=col)
            d.text((x,y),ch,font=font(int(t*.6)),fill=(20,30,50),anchor="mm")
        d.polygon([(cx+s*.55,cy-s*.95),(cx+s*.72,cy-s*.55),(cx+s*.55,cy-s*.68),(cx+s*.38,cy-s*.55)],fill=(240,70,60))
    elif kind == "crossword":
        pat=["CAFE.","A..T.","T.KE.","....."]
        for r in range(4):
            for c in range(5):
                x0=cx-s*.95+c*s*.38; y0=cy-s*.95+r*s*.38
                ch=pat[r][c]
                fill=(250,244,230) if ch!="." else (70,48,34)
                d.rounded_rectangle([x0+s*.015,y0+s*.015,x0+s*.38-s*.015,y0+s*.38-s*.015],int(s*.05),fill=fill)
                if ch!=".":
                    d.text((x0+s*.19,y0+s*.19),ch,font=font(int(s*.24)),fill=(70,42,26),anchor="mm")
        d.polygon([(cx-s*.45,cy+s*.62),(cx+s*.35,cy+s*.62),(cx+s*.22,cy+s*1.0),(cx-s*.32,cy+s*1.0)],fill=accent2)
        d.ellipse([cx-s*.45,cy+s*.5,cx+s*.35,cy+s*.72],fill=(255,255,255))
        d.ellipse([cx-s*.36,cy+s*.54,cx+s*.26,cy+s*.68],fill=(120,72,40))
        d.arc([cx+s*.28,cy+s*.6,cx+s*.68,cy+s*.95],270,90,fill=accent2,width=max(5,int(s*.08)))
    elif kind == "wordsearch":
        rows=["LIONX","XZEBR","A..FO","X..OX","TIGER"]
        for r in range(5):
            for c in range(5):
                x0=cx-s*.9+c*s*.36; y0=cy-s*.9+r*s*.36
                hl=(r==0) or (r==4)
                d.rounded_rectangle([x0+s*.015,y0+s*.015,x0+s*.36-s*.015,y0+s*.36-s*.015],int(s*.05),fill=accent if hl else (244,250,235))
                d.text((x0+s*.18,y0+s*.18),rows[r][c],font=font(int(s*.22)),fill=(34,70,40),anchor="mm")
        d.ellipse([cx+s*.35,cy+s*.35,cx+s*.95,cy+s*.95],outline=accent2,width=max(6,int(s*.1)))
        d.line([(cx+s*.86,cy+s*.86),(cx+s*1.18,cy+s*1.18)],fill=accent2,width=max(8,int(s*.13)))
        for dx in (-1.05,1.05):
            d.polygon([(cx+dx*s,cy-s*.55),(cx+dx*s-s*.14,cy-s*1.05),(cx+dx*s+s*.14,cy-s*1.05)],fill=(70,190,100))
    elif kind == "rhyme":
        for (ch,dx,col) in [("CAT",-.55,accent),("HAT",.55,accent2)]:
            x,y=cx+dx*s,cy-s*.15
            d.rounded_rectangle([x-s*.48,y-s*.62,x+s*.48,y+s*.62],int(s*.12),fill=(255,250,240))
            d.rounded_rectangle([x-s*.48,y-s*.62,x+s*.48,y-s*.34],int(s*.1),fill=col)
            d.text((x,y+s*.18),ch,font=font(int(s*.3)),fill=(70,36,80),anchor="mm")
        d.polygon([(cx-s*.72,cy-s*.95),(cx-s*.6,cy-s*1.28),(cx-s*.42,cy-s*.98)],fill=(255,170,90))
        d.polygon([(cx-s*.38,cy-s*.98),(cx-s*.24,cy-s*1.28),(cx-s*.14,cy-s*.92)],fill=(255,170,90))
        d.ellipse([cx-s*.78,cy-s*1.02,cx-s*.3,cy-s*.55],fill=(255,190,110))
        d.rectangle([cx+s*.18,cy-s*1.0,cx+s*.92,cy-s*.82],fill=(90,60,160))
        d.rectangle([cx+s*.34,cy-s*1.3,cx+s*.76,cy-s*.95],fill=(110,76,190))
        for i,dx in enumerate((-.8,-.4,0,.4,.8)):
            d.polygon(star_pts(cx+dx*s,cy+s*.88,s*.14),fill=accent if i%2==0 else accent2)
    elif kind == "bridge":
        for i in range(6):
            x0=cx-s*1.0+i*s*.34
            d.rounded_rectangle([x0+s*.015,cy-s*.12,x0+s*.34-s*.015,cy+s*.14],int(s*.05),fill=(190,130,75) if i%2==0 else (215,155,90))
        d.line([(cx-s*1.05,cy-s*.55),(cx+s*1.05,cy-s*.55)],fill=accent,width=max(5,int(s*.07)))
        for dx in (-1.0,-.5,0,.5,1.0):
            d.line([(cx+dx*s,cy-s*.55),(cx+dx*s,cy-s*.1)],fill=accent,width=max(4,int(s*.055)))
        for dx in (-.75,.75):
            d.polygon([(cx+dx*s-s*.2,cy+s*.95),(cx+dx*s+s*.2,cy+s*.95),(cx+dx*s+s*.1,cy+s*.14),(cx+dx*s-s*.1,cy+s*.14)],fill=(130,135,150))
        for i in range(4):
            y=cy+s*.55+i*s*.16
            d.arc([cx-s*1.05,y-s*.12,cx-s*.45,y+s*.12],180,360,fill=accent2,width=max(3,int(s*.045)))
            d.arc([cx-s*.3,y-s*.12,cx+s*.3,y+s*.12],180,360,fill=accent2,width=max(3,int(s*.045)))
            d.arc([cx+s*.45,y-s*.12,cx+s*1.05,y+s*.12],180,360,fill=accent2,width=max(3,int(s*.045)))
        d.text((cx,cy-s*.92),"=",font=font(int(s*.55)),fill=(255,255,255),anchor="mm")
    elif kind == "scalebalance":
        d.line([(cx,cy-s*.95),(cx,cy+s*.72)],fill=(210,170,90),width=max(7,int(s*.1)))
        d.line([(cx-s*.95,cy-s*.72),(cx+s*.95,cy-s*.72)],fill=(210,170,90),width=max(7,int(s*.09)))
        d.ellipse([cx-s*.14,cy-s*1.05,cx+s*.14,cy-s*.77],fill=accent)
        for side,lab in ((-1,"3+4"),(1,"7")):
            px=cx+side*s*.8
            d.line([(px,cy-s*.72),(px-s*.34,cy+s*.05)],fill=(240,240,240),width=max(3,int(s*.045)))
            d.line([(px,cy-s*.72),(px+s*.34,cy+s*.05)],fill=(240,240,240),width=max(3,int(s*.045)))
            d.pieslice([px-s*.42,cy-s*.18,px+s*.42,cy+s*.42],0,180,fill=accent2 if side<0 else accent)
            d.text((px,cy-s*.32),lab,font=font(int(s*.3)),fill=(255,255,255),anchor="mm")
        d.polygon([(cx-s*.45,cy+s*1.0),(cx+s*.45,cy+s*1.0),(cx+s*.18,cy+s*.68),(cx-s*.18,cy+s*.68)],fill=(150,110,60))
    elif kind == "primebadge":
        for (lab,dx,dy,col) in [("2",-.68,-.62,accent),("3",.15,-.85,accent2),("5",.78,-.45,accent),("7",-.35,.05,accent2),("11",.55,.35,accent),("13",-.72,.68,accent2)]:
            x,y=cx+dx*s,cy+dy*s
            d.ellipse([x-s*.3,y-s*.3,x+s*.3,y+s*.3],fill=col)
            d.ellipse([x-s*.3,y-s*.3,x+s*.3,y+s*.3],outline=(255,255,255),width=max(3,int(s*.045)))
            d.text((x,y),lab,font=font(int(s*.3)),fill=(24,36,70),anchor="mm")
        d.polygon(star_pts(cx+s*.15,cy+s*.88,s*.3),fill=(255,240,170))
        d.line([(cx-s*1.05,cy+s*1.05),(cx+s*1.05,cy+s*1.05)],fill=accent2,width=max(5,int(s*.07)))
    elif kind == "pizza":
        d.ellipse([cx-s*.95,cy-s*.95,cx+s*.95,cy+s*.95],fill=(245,190,110))
        d.ellipse([cx-s*.8,cy-s*.8,cx+s*.8,cy+s*.8],fill=(255,214,120))
        d.pieslice([cx-s*.8,cy-s*.8,cx+s*.8,cy+s*.8],270,360,fill=(240,90,70))
        d.pieslice([cx-s*.8,cy-s*.8,cx+s*.8,cy+s*.8],0,90,fill=(255,170,80))
        for a in (0,45,90,135):
            import math as _m
            d.line([(cx-_m.cos(_m.radians(a))*s*.8,cy-_m.sin(_m.radians(a))*s*.8),(cx+_m.cos(_m.radians(a))*s*.8,cy+_m.sin(_m.radians(a))*s*.8)],fill=(190,120,60),width=max(4,int(s*.055)))
        for (dx,dy) in [(-.45,-.45),(.45,-.45),(-.45,.45),(.45,.45),(0,-.62),(0,.62)]:
            d.ellipse([cx+dx*s-s*.13,cy+dy*s-s*.13,cx+dx*s+s*.13,cy+dy*s+s*.13],fill=(205,55,45))
            d.ellipse([cx+dx*s-s*.05,cy+dy*s-s*.05,cx+dx*s+s*.05,cy+dy*s+s*.05],fill=(240,110,90))
        for (dx,dy) in [(-.62,.05),(.62,-.05),(-.05,-.35),(.18,.3)]:
            d.ellipse([cx+dx*s-s*.09,cy+dy*s-s*.06,cx+dx*s+s*.09,cy+dy*s+s*.06],fill=(80,190,100))
        d.text((cx,cy+s*1.12),"3/4",font=font(int(s*.34)),fill=(255,255,255),anchor="mm")
    elif kind == "stationclock":
        d.rounded_rectangle([cx-s*.62,cy-s*1.18,cx+s*.62,cy-s*.82],int(s*.08),fill=(52,64,92))
        d.text((cx,cy-s*1.0),"9:45",font=font(int(s*.3)),fill=accent,anchor="mm")
        d.ellipse([cx-s*.85,cy-s*.75,cx+s*.85,cy+s*.95],fill=(250,248,240))
        d.ellipse([cx-s*.85,cy-s*.75,cx+s*.85,cy+s*.95],outline=(52,64,92),width=max(7,int(s*.1)))
        import math as _m
        for i in range(12):
            a=_m.radians(i*30-90)
            r1=s*.68; r2=s*.78
            d.line([(cx+_m.cos(a)*r1,cy+s*.1+_m.sin(a)*r1),(cx+_m.cos(a)*r2,cy+s*.1+_m.sin(a)*r2)],fill=(52,64,92),width=max(4,int(s*.055)))
        d.line([(cx,cy+s*.1),(cx-s*.42,cy-s*.28)],fill=(30,36,56),width=max(9,int(s*.12)))
        d.line([(cx,cy+s*.1),(cx-s*.62,cy+s*.1)],fill=(220,70,60),width=max(7,int(s*.09)))
        d.ellipse([cx-s*.09,cy+s*.01,cx+s*.09,cy+s*.19],fill=accent)
        for dx in (-.8,.8):
            d.line([(cx+dx*s,cy+s*1.18),(cx+dx*s,cy+s*.9)],fill=accent2,width=max(6,int(s*.08)))
        d.line([(cx-s*1.05,cy+s*1.18),(cx+s*1.05,cy+s*1.18)],fill=accent2,width=max(6,int(s*.08)))
    elif kind == "romanruin":
        # stone gate: pillars, carved lintel, dark doorway, steps
        rrs(d, [cx-s*1.02,cy-s*1.08,cx+s*1.02,cy-s*.62],int(s*.1),fill=(150,132,104))
        rrs(d, [cx-s*1.02,cy-s*1.08,cx+s*1.02,cy-s*.62],int(s*.1),outline=accent,width=max(3,int(s*.05)))
        d.text((cx,cy-s*.85),"XIV",font=font(int(s*.42)),fill=(52,40,24),anchor="mm")
        for side in (-1,1):
            px=cx+side*s*.78
            rrs(d, [px-s*.22,cy-s*.62,px+s*.22,cy+s*.82],int(s*.07),fill=(132,116,92))
            for i in range(4):
                y=cy-s*.34+i*s*.3
                d.line([(px-s*.16,y),(px+s*.16,y)],fill=(96,84,64),width=max(3,int(s*.045)))
            d.ellipse([px-s*.11,cy-s*.52,px+s*.11,cy-s*.3],fill=(255,170,60))
        rrs(d, [cx-s*.52,cy-s*.58,cx+s*.52,cy+s*.82],int(s*.08),fill=(34,28,22))
        d.polygon([(cx-s*.3,cy+s*.82),(cx,cy-s*.1),(cx+s*.3,cy+s*.82)],fill=(255,214,110))
        d.text((cx,cy+s*.42),"?",font=font(int(s*.5)),fill=(52,40,24),anchor="mm")
        rrs(d, [cx-s*1.08,cy+s*.82,cx+s*1.08,cy+s*1.02],int(s*.07),fill=(112,98,76))
        d.rectangle([cx-s*.86,cy+s*1.02,cx+s*.86,cy+s*1.18],fill=(92,80,62))
    elif kind == "binarybits":
        # four chunky bit switches: 1 0 1 1 = 13, with place values
        for i,(bit,val) in enumerate([("1","8"),("0","4"),("1","2"),("1","1")]):
            x=cx-s*.99+i*s*.66
            on=bit=="1"
            rrs(d, [x,cy-s*.72,x+s*.56,cy+s*.62],int(s*.1),fill=(36,64,76) if on else (44,52,72))
            rrs(d, [x,cy-s*.72,x+s*.56,cy+s*.62],int(s*.1),outline=accent if on else (130,140,160),width=max(3,int(s*.045)))
            d.ellipse([x+s*.15,cy-s*.62,x+s*.41,cy-s*.36],fill=(140,242,166) if on else (90,98,114))
            d.text((x+s*.28,cy-s*.49),bit,font=font(int(s*.3)),fill=(18,36,26) if on else (220,226,238),anchor="mm")
            rrs(d, [x+s*.13,cy-s*.2,x+s*.43,cy+s*.34],int(s*.07),fill=(16,22,34))
            ky=cy-s*.14 if on else cy+s*.02
            rrs(d, [x+s*.17,ky,x+s*.39,ky+s*.24],int(s*.06),fill=accent2 if on else (140,148,166))
            d.text((x+s*.28,cy+s*.5),"ON" if on else "OFF",font=font(int(s*.17)),fill=(140,242,166) if on else (170,178,196),anchor="mm")
            d.text((x+s*.28,cy-s*.95),val,font=font(int(s*.34)),fill=accent2 if on else (255,255,255),anchor="mm")
        d.text((cx,cy+s*.95),"1101 = 13",font=font(int(s*.36)),fill=(255,255,255),anchor="mm")
    elif kind == "geopin":
        # stylized world map panel with a big dropped pin
        rrs(d, [cx-s*1.12,cy-s*.78,cx+s*1.12,cy+s*.78],int(s*.14),fill=(41,107,168))
        rrs(d, [cx-s*1.12,cy-s*.78,cx+s*1.12,cy+s*.78],int(s*.14),outline=accent2,width=max(3,int(s*.05)))
        for (dx,dy,rx,ry,col) in [(-.68,-.34,.4,.3,(107,184,107)),(-.42,.34,.26,.36,(92,173,97)),(.02,-.4,.3,.24,(140,191,115)),(.08,.18,.3,.42,(209,179,107)),(.66,-.3,.42,.34,(122,184,102)),(.72,.42,.3,.24,(217,158,97))]:
            d.ellipse([cx+(dx-rx)*s,cy+(dy-ry)*s,cx+(dx+rx)*s,cy+(dy+ry)*s],fill=col)
        for gx in (-.56,0,.56):
            d.line([(cx+gx*s,cy-s*.7),(cx+gx*s,cy+s*.7)],fill=(255,255,255),width=max(2,int(s*.028)))
        d.line([(cx-s*1.04,cy),(cx+s*1.04,cy)],fill=(255,255,255),width=max(2,int(s*.028)))
        px,py=cx+s*.34,cy-s*.08
        d.ellipse([px-s*.34,py+s*.62,px+s*.34,py+s*.86],outline=accent2,width=max(3,int(s*.05)))
        d.polygon([(px-s*.3,py-s*.18),(px+s*.3,py-s*.18),(px,py+s*.72)],fill=accent)
        d.ellipse([px-s*.36,py-s*.86,px+s*.36,py-s*.14],fill=accent)
        d.ellipse([px-s*.17,py-s*.67,px+s*.17,py-s*.33],fill=(255,255,255))
        d.text((cx-s*.55,cy+s*1.02),"?",font=font(int(s*.55)),fill=(255,255,255),anchor="mm")
        d.polygon([(cx+s*.42,cy+s*.88),(cx+s*.62,cy+s*1.16),(cx+s*.22,cy+s*1.16)],fill=accent2)
    elif kind == "flagvoyage":
        # mast with a striped flag over a little sailing ship
        d.line([(cx-s*.72,cy-s*1.12),(cx-s*.72,cy+s*.42)],fill=(110,76,44),width=max(5,int(s*.08)))
        d.ellipse([cx-s*.82,cy-s*1.24,cx-s*.62,cy-s*1.04],fill=accent)
        fx0,fx1,fy0,fy1=cx-s*.68,cx+s*.78,cy-s*1.08,cy-s*.28
        for i,col in enumerate([(38,84,168),(255,255,255),(224,64,72)]):
            d.rectangle([fx0,fy0+(fy1-fy0)*i/3,fx1,fy0+(fy1-fy0)*(i+1)/3+1],fill=col)
        d.ellipse([cx-s*.08,cy-s*.92,cx+s*.38,cy-s*.46],fill=(255,214,80))
        d.rectangle([fx0,fy0,fx1,fy1],outline=(28,44,72),width=max(3,int(s*.045)))
        d.polygon([(cx-s*.62,cy+s*.42),(cx+s*.72,cy+s*.42),(cx+s*.48,cy+s*.82),(cx-s*.38,cy+s*.82)],fill=(128,82,44))
        d.polygon([(cx-s*.6,cy+s*.34),(cx-s*.6,cy-s*.2),(cx-s*.08,cy+s*.34)],fill=(255,248,232))
        for i in range(3):
            y=cy+s*.98+i*s*.17
            for j in range(3):
                x=cx-s*.95+j*s*.72+(s*.3 if i%2 else 0)
                d.arc([x,y-s*.12,x+s*.55,y+s*.12],180,360,fill=accent2,width=max(3,int(s*.05)))
    elif kind == "triviatable":
        # round tavern table with chairs, a mug and a question card
        for side in (-1,1):
            px=cx+side*s*.86
            rrs(d, [px-s*.17,cy-s*.34,px+s*.17,cy+s*.5],int(s*.08),fill=(92,56,30))
            rrs(d, [px-s*.17,cy+s*.34,px+s*.17,cy+s*.56],int(s*.07),fill=(74,44,24))
        d.ellipse([cx-s*.72,cy-s*.52,cx+s*.72,cy+s*.72],fill=(140,92,46))
        d.ellipse([cx-s*.72,cy-s*.52,cx+s*.72,cy+s*.72],outline=accent,width=max(4,int(s*.06)))
        d.ellipse([cx-s*.52,cy-s*.34,cx+s*.52,cy+s*.54],fill=(168,116,61))
        rrs(d, [cx-s*.34,cy-s*.28,cx+s*.3,cy+s*.34],int(s*.07),fill=(245,230,199))
        d.text((cx-s*.02,cy+s*.03),"?",font=font(int(s*.52)),fill=(122,74,32),anchor="mm")
        rrs(d, [cx+s*.38,cy+s*.22,cx+s*.64,cy+s*.58],int(s*.06),fill=(196,120,52))
        d.arc([cx+s*.52,cy+s*.26,cx+s*.82,cy+s*.54],-80,80,fill=(196,120,52),width=max(3,int(s*.05)))
        d.ellipse([cx+s*.36,cy+s*.16,cx+s*.66,cy+s*.3],fill=(255,244,214))
        d.line([(cx,cy-s*1.18),(cx,cy-s*.86)],fill=(70,46,26),width=max(4,int(s*.055)))
        d.ellipse([cx-s*.3,cy-s*1.02,cx+s*.3,cy-s*.62],fill=(255,205,110))
        d.polygon([(cx-s*.42,cy-s*.88),(cx+s*.42,cy-s*.88),(cx+s*.24,cy-s*1.14),(cx-s*.24,cy-s*1.14)],fill=(84,56,32))
        for i,lab in enumerate(["A","B","C"]):
            x=cx-s*.62+i*s*.62
            d.ellipse([x-s*.2,cy+s*.82,x+s*.2,cy+s*1.22],fill=accent if i==1 else accent2)
            d.text((x,cy+s*1.02),lab,font=font(int(s*.3)),fill=(40,28,16),anchor="mm")

    elif kind == "estimatejar":
        # glass jar brimming with marbles, wooden lid, guess badge
        rrs(d, [cx - s * .62, cy - s * .62, cx + s * .62, cy + s * .92], int(s * .16), fill=(190, 224, 245))
        marble_cols = [accent, accent2, (245, 110, 100), (150, 220, 140), (200, 150, 250), (255, 170, 90)]
        spots = [(-.38, .68), (-.05, .72), (.30, .66), (-.42, .38), (-.10, .42), (.24, .38), (.46, .42),
                 (-.30, .08), (.02, .12), (.34, .08), (-.14, -.20), (.20, -.18), (-.40, -.16)]
        for idx, (dx, dy) in enumerate(spots):
            x, y = cx + dx * s, cy + dy * s
            d.ellipse([x - s * .17, y - s * .17, x + s * .17, y + s * .17], fill=marble_cols[idx % len(marble_cols)])
            d.ellipse([x - s * .10, y - s * .11, x - s * .02, y - s * .03], fill=(255, 255, 255))
        rrs(d, [cx - s * .62, cy - s * .62, cx + s * .62, cy + s * .92], int(s * .16), outline=(240, 250, 255), width=max(3, int(s * .05)))
        rrs(d, [cx - s * .50, cy - s * .50, cx - s * .36, cy + s * .70], int(s * .025), fill=(255, 255, 255))
        rrs(d, [cx - s * .56, cy - s * .92, cx + s * .56, cy - s * .60], int(s * .10), fill=(190, 130, 70))
        rrs(d, [cx - s * .56, cy - s * .92, cx + s * .56, cy - s * .80], int(s * .03), fill=(225, 165, 95))
        d.ellipse([cx + s * .38, cy + s * .62, cx + s * 1.02, cy + s * 1.26], fill=accent)
        d.ellipse([cx + s * .38, cy + s * .62, cx + s * 1.02, cy + s * 1.26], outline=(255, 255, 255), width=max(3, int(s * .045)))
        d.text((cx + s * .70, cy + s * .94), "?", font=font(int(s * .44)), fill=(40, 50, 90), anchor="mm")
    elif kind == "oddstars":
        # grid of constellation cards, one ringed as the odd one out
        base_pts = [(-.28, -.30), (-.05, -.05), (.22, -.26), (.30, .14), (.02, .30), (-.30, .22)]
        for row in range(3):
            for col in range(3):
                x = cx + (col - 1) * s * .68
                y = cy + (row - 1) * s * .68
                odd = (row == 1 and col == 2)
                fill = (52, 78, 140) if odd else (30, 42, 96)
                rrs(d, [x - s * .30, y - s * .30, x + s * .30, y + s * .30], int(s * .08), fill=fill, outline=(120, 160, 230), width=max(2, int(s * .025)))
                pts = [(x + dx * s, y + dy * s) for dx, dy in base_pts]
                if odd:
                    pts = pts[:3] + pts[4:]
                d.line(pts, fill=(150, 195, 255), width=max(2, int(s * .03)))
                for px, py in pts:
                    d.polygon(star_pts(px, py, s * .085), fill=accent)
                if odd:
                    d.ellipse([x - s * .38, y - s * .38, x + s * .38, y + s * .38], outline=accent2, width=max(3, int(s * .05)))
        d.polygon(star_pts(cx - s * .95, cy - s * 1.02, s * .16), fill=accent)
        d.polygon(star_pts(cx + s * 1.0, cy + s * .98, s * .13), fill=accent2)
    elif kind == "shadowpuppet":
        # coloured fox puppet in a spotlight, its black shadow beside it
        cone = [(cx - s * .95, cy - s * 1.05), (cx - s * .15, cy - s * 1.05), (cx + s * .05, cy + s * .95), (cx - s * 1.15, cy + s * .95)]
        d.polygon(cone, fill=(255, 240, 190))
        for ox, col, dark in [(-.55, (245, 140, 60), (200, 100, 40)), (.58, (24, 20, 34), (24, 20, 34))]:
            x, y = cx + ox * s, cy + s * .05
            d.polygon([(x + s * .18, y + s * .10), (x + s * .58, y - s * .30), (x + s * .62, y + s * .34), (x + s * .28, y + s * .52)], fill=dark)
            d.ellipse([x - s * .34, y + s * .02, x + s * .38, y + s * .62], fill=col)
            d.polygon([(x - s * .52, y - s * .52), (x - s * .34, y - s * .08), (x - s * .16, y - s * .54)], fill=col)
            d.polygon([(x - s * .20, y - s * .56), (x - s * .04, y - s * .12), (x + s * .08, y - s * .58)], fill=col)
            d.ellipse([x - s * .50, y - s * .42, x + s * .02, y + s * .10], fill=col)
            d.polygon([(x - s * .46, y - s * .04), (x - s * .74, y + s * .14), (x - s * .40, y + s * .24)], fill=lerp_c(col, (255, 255, 255), .45) if ox < 0 else col)
            for lx in (-.20, .22):
                d.rectangle([x + (lx - .07) * s, y + s * .52, x + (lx + .07) * s, y + s * .86], fill=dark)
            if ox < 0:
                d.ellipse([x - s * .36, y - s * .30, x - s * .24, y - s * .18], fill=(255, 255, 255))
                d.ellipse([x - s * .33, y - s * .27, x - s * .27, y - s * .21], fill=(20, 20, 30))
        d.line([(cx - s * 1.05, cy + s * .98), (cx + s * 1.05, cy + s * .98)], fill=accent, width=max(4, int(s * .06)))
        for dx in (-.9, -.45, 0, .45, .9):
            d.ellipse([cx + dx * s - s * .07, cy - s * 1.18, cx + dx * s + s * .07, cy - s * 1.04], fill=accent2)
    elif kind == "footprints":
        # a trail of prints crossing a dirt path between pine trees
        d.polygon([(cx - s * 1.15, cy + s * .55), (cx + s * 1.15, cy - s * .15), (cx + s * 1.15, cy + s * .45), (cx - s * 1.15, cy + s * 1.15)], fill=(196, 162, 112))
        for tx, ts in [(-.95, .62), (.92, .72), (-.55, .42)]:
            x, y = cx + tx * s, cy - s * .55
            d.rectangle([x - s * .05 * ts, y, x + s * .05 * ts, y + s * .42 * ts], fill=(110, 76, 44))
            for lvl in range(3):
                w = s * ts * (.52 - lvl * .13)
                yy = y - lvl * s * ts * .34
                d.polygon([(x - w, yy), (x + w, yy), (x, yy - s * ts * .55)], fill=(44, 120, 66))
        trail = [(-.78, .78), (-.38, .48), (.02, .72), (.42, .40), (.80, .58)]
        for idx, (dx, dy) in enumerate(trail):
            x, y = cx + dx * s, cy + dy * s
            r = s * .20
            d.ellipse([x - r, y - r * .78, x + r, y + r * .78], fill=(112, 80, 48))
            for ti in range(4):
                a = -0.85 + ti * 0.57
                tx2, ty2 = x + math.cos(a) * r * 1.25, y + math.sin(a) * r * 1.05
                d.ellipse([tx2 - r * .34, ty2 - r * .26, tx2 + r * .34, ty2 + r * .26], fill=(112, 80, 48))
        d.polygon(star_pts(cx + s * .95, cy - s * .95, s * .15), fill=accent)
    elif kind == "camocreature":
        # frog eyes and body peeking from layered jungle leaves
        leaf_cols = [(36, 110, 58), (52, 140, 70), (74, 168, 84), (28, 92, 48)]
        leaf_spots = [(-.72, -.55, -.7), (.10, -.82, .2), (.78, -.45, .8), (-.88, .18, -1.2),
                      (.88, .30, 1.3), (-.55, .82, -2.4), (.55, .85, 2.5), (0, .95, 3.1)]
        for idx, (dx, dy, rot) in enumerate(leaf_spots):
            x, y = cx + dx * s, cy + dy * s
            pts = []
            for k in range(13):
                t = k / 12
                w = math.sin(t * math.pi) * s * .30
                pts.append((x + math.cos(rot) * (t - .5) * s * 1.15 - math.sin(rot) * w,
                            y + math.sin(rot) * (t - .5) * s * 1.15 + math.cos(rot) * w))
            for k in range(12, -1, -1):
                t = k / 12
                w = math.sin(t * math.pi) * s * .30
                pts.append((x + math.cos(rot) * (t - .5) * s * 1.15 + math.sin(rot) * w,
                            y + math.sin(rot) * (t - .5) * s * 1.15 - math.cos(rot) * w))
            d.polygon(pts, fill=leaf_cols[idx % len(leaf_cols)])
        frog = (96, 178, 84)
        d.ellipse([cx - s * .52, cy - s * .18, cx + s * .52, cy + s * .68], fill=frog)
        d.ellipse([cx - s * .32, cy + s * .22, cx + s * .32, cy + s * .66], fill=(190, 232, 160))
        for dx in (-.30, .30):
            d.ellipse([cx + dx * s - s * .17, cy - s * .48, cx + dx * s + s * .17, cy - s * .14], fill=frog)
            d.ellipse([cx + dx * s - s * .11, cy - s * .42, cx + dx * s + s * .11, cy - s * .20], fill=(255, 255, 255))
            d.ellipse([cx + dx * s - s * .055, cy - s * .365, cx + dx * s + s * .055, cy - s * .255], fill=(18, 28, 18))
        d.arc([cx - s * .26, cy - s * .02, cx + s * .26, cy + s * .34], 15, 165, fill=(40, 96, 48), width=max(3, int(s * .05)))
        d.ellipse([cx - s * .78, cy + s * .48, cx - s * .34, cy + s * .76], fill=lerp_c(frog, (0, 0, 0), .18))
        d.ellipse([cx + s * .34, cy + s * .48, cx + s * .78, cy + s * .76], fill=lerp_c(frog, (0, 0, 0), .18))
        d.polygon(star_pts(cx + s * .92, cy - s * .92, s * .14), fill=accent)

    elif kind == "stroopword":
        # word card: RED spelled in blue ink, color buttons below
        rrs(d, [cx-s*1.05, cy-s*1.0, cx+s*1.05, cy+s*.25], int(s*.12), fill=(248,248,252), outline=accent, width=max(3,int(s*.05)))
        d.text((cx, cy-s*.38), "RED", font=font(int(s*.62)), fill=(52,110,240), anchor="mm")
        cols = [(235,70,60),(52,110,240),(60,190,90),(250,200,60)]
        for i, c in enumerate(cols):
            x = cx + (i-1.5)*s*.56
            d.ellipse([x-s*.23, cy+s*.42, x+s*.23, cy+s*.88], fill=c, outline=(255,255,255), width=max(3,int(s*.04)))
        d.polygon(star_pts(cx+s*.95, cy-s*1.05, s*.15), fill=accent2)
    elif kind == "duelhat":
        # cowboy hat over crossed revolver silhouettes / star badge
        d.ellipse([cx-s*1.15, cy-s*.28, cx+s*1.15, cy+s*.30], fill=(146,96,52))
        d.ellipse([cx-s*1.15, cy-s*.28, cx+s*1.15, cy+s*.30], outline=(96,60,30), width=max(3,int(s*.045)))
        rrs(d, [cx-s*.58, cy-s*1.02, cx+s*.58, cy-s*.05], int(s*.22), fill=(170,114,62))
        rrs(d, [cx-s*.58, cy-s*.34, cx+s*.58, cy-s*.05], int(s*.08), fill=(92,52,28))
        d.polygon(star_pts(cx, cy-s*.62, s*.24), fill=accent)
        for sgn in (-1, 1):
            x = cx + sgn*s*.55
            d.line([(x, cy+s*.42), (x+sgn*s*.42, cy+s*.78)], fill=(70,70,84), width=max(4,int(s*.11)))
            rrs(d, [min(x, x+sgn*s*.5), cy+s*.72, max(x, x+sgn*s*.5), cy+s*.92], int(s*.06), fill=(120,76,40))
        d.ellipse([cx-s*.16, cy+s*.52, cx+s*.16, cy+s*.84], fill=accent, outline=(255,255,255), width=max(3,int(s*.04)))
    elif kind == "stopwatch":
        rrs(d, [cx-s*.14, cy-s*1.22, cx+s*.14, cy-s*.92], int(s*.06), fill=accent)
        d.line([(cx, cy-s*.95), (cx, cy-s*.72)], fill=accent, width=max(4,int(s*.09)))
        d.ellipse([cx-s*.92, cy-s*.85, cx+s*.92, cy+s*.99], fill=(240,248,255), outline=accent, width=max(4,int(s*.07)))
        for i in range(12):
            a = i*math.pi/6
            d.line([(cx+math.cos(a)*s*.74, cy+s*.07+math.sin(a)*s*.74),
                    (cx+math.cos(a)*s*.84, cy+s*.07+math.sin(a)*s*.84)], fill=(40,70,110), width=max(2,int(s*.035)))
        a = -math.pi/2 + 2.2
        d.line([(cx, cy+s*.07), (cx+math.cos(a)*s*.66, cy+s*.07+math.sin(a)*s*.66)], fill=(235,70,60), width=max(4,int(s*.07)))
        d.ellipse([cx-s*.10, cy-s*.03, cx+s*.10, cy+s*.17], fill=(40,70,110))
        d.polygon(star_pts(cx+s*.92, cy-s*.95, s*.15), fill=accent2)
    elif kind == "sproutpot":
        # terracotta pot with sprout and watering drops, weed aside
        d.polygon([(cx-s*.62, cy+s*.18), (cx+s*.62, cy+s*.18), (cx+s*.46, cy+s*1.02), (cx-s*.46, cy+s*1.02)], fill=(198,104,58))
        rrs(d, [cx-s*.72, cy-s*.02, cx+s*.72, cy+s*.24], int(s*.08), fill=(224,128,74))
        d.line([(cx, cy), (cx, cy-s*.72)], fill=(52,160,80), width=max(4,int(s*.09)))
        for sgn, yy in [(-1,-.52),(1,-.72)]:
            pts = []
            for k in range(13):
                t = k/12
                w = math.sin(t*math.pi)*s*.20
                pts.append((cx+sgn*t*s*.72, cy+yy*s - t*s*.28 - w*.4))
            for k in range(12,-1,-1):
                t = k/12
                w = math.sin(t*math.pi)*s*.20
                pts.append((cx+sgn*t*s*.72, cy+yy*s - t*s*.28 + w*.6))
            d.polygon(pts, fill=(84,205,110) if sgn<0 else (110,225,130))
        for dx, dy in [(-.85,-.75),(-.6,-1.05),(0.75,-.95)]:
            x, y = cx+dx*s, cy+dy*s
            d.polygon([(x, y-s*.16), (x+s*.11, y+s*.08), (x-s*.11, y+s*.08)], fill=(110,200,255))
            d.ellipse([x-s*.11, y-s*.02, x+s*.11, y+s*.20], fill=(110,200,255))
        d.polygon(star_pts(cx+s*.92, cy+s*.85, s*.14), fill=accent)
    elif kind == "numberballoons":
        balloons = [(-.58,-.42,(240,90,110),"1"), (.05,-.72,(250,200,70),"2"), (.66,-.36,(90,180,250),"3"), (-.1,.18,(120,225,150),"4")]
        for dx, dy, c, num in balloons:
            x, y = cx+dx*s, cy+dy*s
            d.line([(x, y+s*.52), (x+math.sin(dx*7)*s*.12, y+s*1.05)], fill=(255,255,255), width=max(2,int(s*.03)))
            d.ellipse([x-s*.40, y-s*.48, x+s*.40, y+s*.48], fill=c, outline=(255,255,255), width=max(3,int(s*.04)))
            d.ellipse([x-s*.26, y-s*.36, x-s*.06, y-s*.10], fill=(255,255,255))
            d.polygon([(x-s*.08, y+s*.46), (x+s*.08, y+s*.46), (x, y+s*.60)], fill=c)
            d.text((x, y), num, font=font(int(s*.5)), fill=(255,255,255), anchor="mm")
    elif kind == "targetrings":
        for r, c in [(.98,(245,245,250)),(.78,(225,60,55)),(.56,(245,245,250)),(.36,(225,60,55)),(.18,(250,205,70))]:
            d.ellipse([cx-r*s, cy-r*s, cx+r*s, cy+r*s], fill=c)
        d.line([(cx+s*.12, cy-s*.12), (cx+s*.95, cy-s*.95)], fill=(120,80,40), width=max(4,int(s*.07)))
        d.polygon([(cx+s*.95, cy-s*.95), (cx+s*.62, cy-s*.98), (cx+s*.98, cy-s*.62)], fill=accent2)
        d.polygon([(cx-s*1.05, cy+s*.72), (cx-s*.72, cy+s*.72), (cx-s*.72, cy+s*1.02), (cx-s*1.05, cy+s*1.02)], fill=(255,255,255))
        d.line([(cx-s*1.05, cy+s*.6), (cx-s*1.05, cy+s*1.1)], fill=(90,60,35), width=max(3,int(s*.05)))
    elif kind == "leftrightarrows":
        # left arrow on right side, right arrow on left side (conflict)
        for dx, dy, sgn, c in [(.48,-.48,-1,(255,120,110)), (-.48,.42,1,(110,210,255))]:
            x, y = cx+dx*s, cy+dy*s
            rrs(d, [x-s*.52, y-s*.42, x+s*.52, y+s*.42], int(s*.12), fill=(245,248,255), outline=c, width=max(3,int(s*.05)))
            d.polygon([(x+sgn*s*.36, y), (x+sgn*s*.02, y-s*.26), (x+sgn*s*.02, y-s*.11),
                       (x-sgn*s*.36, y-s*.11), (x-sgn*s*.36, y+s*.11), (x+sgn*s*.02, y+s*.11),
                       (x+sgn*s*.02, y+s*.26)], fill=c)
        d.polygon(star_pts(cx, cy-s*1.02, s*.15), fill=accent)
    elif kind == "tightrope":
        d.line([(cx-s*1.18, cy+s*.42), (cx+s*1.18, cy+s*.42)], fill=(255,255,255), width=max(3,int(s*.045)))
        for sgn in (-1,1):
            x = cx+sgn*s*1.05
            rrs(d, [x-s*.16, cy-s*.55, x+s*.16, cy+s*1.05], int(s*.06), fill=(96,64,140))
            d.polygon([(x-s*.28, cy-s*.55), (x+s*.28, cy-s*.55), (x, cy-s*1.0)], fill=accent2)
        # walker with balance pole + treasure chest
        d.line([(cx-s*.85, cy-s*.62), (cx+s*.85, cy-s*.30)], fill=(220,170,90), width=max(4,int(s*.06)))
        d.ellipse([cx-s*.17, cy-s*.78, cx+s*.17, cy-s*.44], fill=(255,205,160))
        rrs(d, [cx-s*.20, cy-s*.96, cx+s*.20, cy-s*.72], int(s*.08), fill=(235,80,90))
        d.line([(cx, cy-s*.45), (cx-s*.05, cy+s*.05)], fill=(70,140,230), width=max(5,int(s*.13)))
        d.line([(cx-s*.05, cy+s*.05), (cx-s*.28, cy+s*.40)], fill=(50,60,110), width=max(4,int(s*.09)))
        d.line([(cx-s*.05, cy+s*.05), (cx+s*.22, cy+s*.38)], fill=(50,60,110), width=max(4,int(s*.09)))
        rrs(d, [cx+s*.30, cy-s*.72, cx+s*.72, cy-s*.36], int(s*.07), fill=(150,96,44), outline=accent, width=max(3,int(s*.04)))
        d.ellipse([cx+s*.44, cy-s*.62, cx+s*.58, cy-s*.48], fill=accent)
        for dx in (-.6, 0, .6):
            d.ellipse([cx+dx*s-s*.09, cy+s*.62, cx+dx*s+s*.09, cy+s*.80], fill=accent, outline=(255,255,255), width=max(2,int(s*.03)))
    elif kind == "bazaarbricks":
        cols = [(240,100,90),(250,180,70),(110,220,150),(100,180,250),(200,130,240)]
        for row in range(3):
            for col in range(4):
                x = cx + (col-1.5)*s*.56
                y = cy - s*.78 + row*s*.40
                rrs(d, [x-s*.25, y-s*.17, x+s*.25, y+s*.17], int(s*.06), fill=cols[(row+col)%5], outline=(255,255,255), width=max(2,int(s*.03)))
        d.ellipse([cx-s*.14, cy+s*.28, cx+s*.14, cy+s*.56], fill=(255,255,255), outline=accent, width=max(3,int(s*.04)))
        rrs(d, [cx-s*.72, cy+s*.82, cx+s*.72, cy+s*1.02], int(s*.09), fill=accent2, outline=(255,255,255), width=max(3,int(s*.04)))
        d.polygon(star_pts(cx+s*.88, cy+s*.45, s*.16), fill=accent)
    elif kind == "serpentrune":
        # coiled serpent around a glowing rune stone
        pts = []
        for i in range(41):
            t = i/40
            a = t*math.pi*3.4 + .6
            r = s*(.28 + t*.72)
            pts.append((cx+math.cos(a)*r, cy+s*.18+math.sin(a)*r*.72))
        d.line(pts, fill=(64,190,120), width=max(6,int(s*.20)))
        d.line(pts, fill=(120,230,160), width=max(3,int(s*.08)))
        hx, hy = pts[-1]
        d.ellipse([hx-s*.24, hy-s*.20, hx+s*.24, hy+s*.20], fill=(84,210,140))
        d.ellipse([hx-s*.13, hy-s*.12, hx-s*.03, hy-s*.02], fill=(20,40,28))
        d.ellipse([hx+s*.05, hy-s*.12, hx+s*.15, hy-s*.02], fill=(20,40,28))
        d.line([(hx+s*.22, hy), (hx+s*.42, hy-s*.06)], fill=(240,90,100), width=max(3,int(s*.045)))
        d.line([(hx+s*.22, hy), (hx+s*.42, hy+s*.08)], fill=(240,90,100), width=max(3,int(s*.045)))
        rrs(d, [cx-s*.26, cy-s*.92, cx+s*.26, cy-s*.34], int(s*.10), fill=(70,84,96), outline=accent, width=max(3,int(s*.05)))
        d.text((cx, cy-s*.63), "R", font=font(int(s*.44)), fill=accent, anchor="mm")
    elif kind == "potionflask":
        # two paddles + orb through a bubbling flask
        for sgn, c in [(-1, accent), (1, accent2)]:
            x = cx + sgn*s*.98
            rrs(d, [x-s*.11, cy-s*.62, x+s*.11, cy+s*.62], int(s*.09), fill=c, outline=(255,255,255), width=max(2,int(s*.03)))
            d.polygon([(x-s*.20, cy-s*.62), (x+s*.20, cy-s*.62), (x, cy-s*1.02)], fill=(96,64,160))
        rrs(d, [cx-s*.10, cy-s*.95, cx+s*.10, cy-s*.45], int(s*.05), fill=(190,225,240))
        d.ellipse([cx-s*.42, cy-s*.50, cx+s*.42, cy+s*.55], fill=(120,230,190), outline=(240,255,250), width=max(3,int(s*.045)))
        d.ellipse([cx-s*.42, cy+s*.02, cx+s*.42, cy+s*.55], fill=(70,200,160))
        for dx, dy, r in [(-.18,.28,.09),(.10,.40,.07),(.20,.12,.06),(-.05,-.05,.05)]:
            d.ellipse([cx+dx*s-r*s, cy+dy*s-r*s, cx+dx*s+r*s, cy+dy*s+r*s], fill=(235,255,245))
        d.ellipse([cx-s*.72, cy-s*.14, cx-s*.44, cy+s*.14], fill=(255,240,190), outline=accent, width=max(2,int(s*.03)))
        d.line([(cx-s*.44, cy), (cx-s*.20, cy)], fill=(255,255,255), width=max(2,int(s*.035)))
    elif kind == "minershiport":
        # asteroid with ore crystals + little ship + station ring
        pts = []
        for i in range(11):
            a = i/11*math.pi*2
            r = s*(.62 + .16*math.sin(i*2.7))
            pts.append((cx-s*.28+math.cos(a)*r, cy+s*.18+math.sin(a)*r*.86))
        d.polygon(pts, fill=(128,118,112), outline=(200,190,180))
        for dx, dy in [(-.55,.05),(-.15,.42),(-.35,-.25)]:
            x, y = cx+dx*s, cy+dy*s
            d.polygon([(x, y-s*.20), (x+s*.12, y+s*.06), (x-s*.12, y+s*.06)], fill=accent)
            d.polygon([(x+s*.14, y-s*.10), (x+s*.24, y+s*.10), (x+s*.04, y+s*.10)], fill=accent2)
        # ship top-right with flame
        sx, sy = cx+s*.62, cy-s*.62
        d.polygon([(sx+s*.34, sy), (sx-s*.18, sy-s*.24), (sx-s*.05, sy), (sx-s*.18, sy+s*.24)], fill=(235,240,250), outline=accent2)
        d.ellipse([sx+s*.02, sy-s*.10, sx+s*.22, sy+s*.10], fill=accent2)
        d.polygon([(sx-s*.16, sy-s*.12), (sx-s*.52, sy), (sx-s*.16, sy+s*.12)], fill=(255,170,70))
        d.polygon(star_pts(cx-s*.95, cy-s*.85, s*.13), fill=(255,255,255))
        d.polygon(star_pts(cx+s*.95, cy+s*.72, s*.11), fill=accent)
        d.ellipse([cx+s*.55, cy+s*.55, cx+s*1.02, cy+s*1.0], outline=(180,220,255), width=max(3,int(s*.05)))
    elif kind == "gardenpest":
        # cute beetle pest + foam dart + sprout
        d.ellipse([cx-s*.52, cy-s*.55, cx+s*.52, cy+s*.45], fill=(110,200,90), outline=(255,255,255), width=max(3,int(s*.04)))
        d.line([(cx, cy-s*.55), (cx, cy+s*.45)], fill=(60,140,60), width=max(3,int(s*.05)))
        for sgn in (-1, 1):
            for i in range(3):
                y = cy-s*.25+i*s*.28
                d.line([(cx+sgn*s*.48, y), (cx+sgn*s*.82, y+s*.16)], fill=(60,120,60), width=max(3,int(s*.055)))
            d.line([(cx+sgn*s*.16, cy-s*.52), (cx+sgn*s*.42, cy-s*.88)], fill=(60,120,60), width=max(3,int(s*.045)))
            d.ellipse([cx+sgn*s*.42-s*.09, cy-s*.97, cx+sgn*s*.42+s*.09, cy-s*.79], fill=accent)
        for dx, dy in [(-.28,-.15),(.28,-.15),(-.25,.22),(.25,.22)]:
            d.ellipse([cx+dx*s-s*.11, cy+dy*s-s*.11, cx+dx*s+s*.11, cy+dy*s+s*.11], fill=(70,160,80))
        d.ellipse([cx-s*.30, cy-s*.78, cx-s*.08, cy-s*.56], fill=(255,255,255))
        d.ellipse([cx+s*.08, cy-s*.78, cx+s*.30, cy-s*.56], fill=(255,255,255))
        d.ellipse([cx-s*.24, cy-s*.72, cx-s*.13, cy-s*.61], fill=(30,40,30))
        d.ellipse([cx+s*.13, cy-s*.72, cx+s*.24, cy-s*.61], fill=(30,40,30))
        # foam dart from below + sprout
        d.polygon([(cx, cy+s*.52), (cx-s*.13, cy+s*.86), (cx+s*.13, cy+s*.86)], fill=accent2)
        rrs(d, [cx-s*.16, cy+s*.84, cx+s*.16, cy+s*1.05], int(s*.05), fill=(245,248,255))
        for sgn in (-1, 1):
            x = cx+sgn*s*.85
            d.line([(x, cy+s*1.02), (x, cy+s*.62)], fill=(70,190,90), width=max(3,int(s*.05)))
            d.ellipse([x-s*.22, cy+s*.38, x+s*.02, cy+s*.64], fill=(110,225,130))
            d.ellipse([x-s*.02, cy+s*.34, x+s*.22, cy+s*.60], fill=(140,240,160))
    elif kind == "jetpack":
        # canyon pillars + jetpack hero
        for sgn in (-1, 1):
            x = cx+sgn*s*.88
            d.polygon([(x-s*.34, cy+s*1.08), (x-s*.26, cy-s*.10), (x+s*.10, cy-s*.34), (x+s*.34, cy+s*1.08)], fill=(198,104,66))
            d.polygon([(x-s*.26, cy-s*.10), (x+s*.10, cy-s*.34), (x+s*.16, cy+s*.30), (x-s*.18, cy+s*.42)], fill=(228,140,88))
            d.line([(x-s*.30, cy+s*.55), (x+s*.30, cy+s*.55)], fill=(160,76,48), width=max(3,int(s*.05)))
        d.polygon([(cx-s*.30, cy-s*1.08), (cx+s*.34, cy-s*1.08), (cx+s*.22, cy-s*.62), (cx-s*.18, cy-s*.70)], fill=(198,104,66))
        # hero
        d.ellipse([cx-s*.20, cy-s*.52, cx+s*.20, cy-s*.12], fill=(255,208,165))
        d.arc([cx-s*.24, cy-s*.58, cx+s*.24, cy-s*.10], 180, 360, fill=(240,90,80), width=max(4,int(s*.10)))
        rrs(d, [cx-s*.52, cy-s*.34, cx-s*.24, cy+s*.30], int(s*.09), fill=(150,165,185), outline=(240,248,255), width=max(2,int(s*.03)))
        rrs(d, [cx+s*.24, cy-s*.34, cx+s*.52, cy+s*.30], int(s*.09), fill=(150,165,185), outline=(240,248,255), width=max(2,int(s*.03)))
        rrs(d, [cx-s*.22, cy-s*.16, cx+s*.22, cy+s*.36], int(s*.09), fill=accent2)
        for sgn in (-1, 1):
            x = cx+sgn*s*.38
            d.polygon([(x-s*.13, cy+s*.30), (x+s*.13, cy+s*.30), (x, cy+s*.92)], fill=(255,170,70))
            d.polygon([(x-s*.07, cy+s*.30), (x+s*.07, cy+s*.30), (x, cy+s*.66)], fill=(255,230,150))
        d.line([(cx-s*.10, cy+s*.36), (cx-s*.30, cy+s*.72)], fill=(60,70,130), width=max(4,int(s*.11)))
        d.line([(cx+s*.10, cy+s*.36), (cx+s*.34, cy+s*.66)], fill=(60,70,130), width=max(4,int(s*.11)))
        d.polygon(star_pts(cx+s*.68, cy-s*.78, s*.14), fill=accent)
    elif kind == "grapplehook":
        # rooftops + swinging courier + anchor hook
        for dx, w, h, c in [(-.78,.62,.78,(86,70,130)), (.72,.72,1.0,(70,58,116))]:
            x = cx+dx*s
            rrs(d, [x-w*s/2, cy+s*(1.08-h), x+w*s/2, cy+s*1.08], int(s*.04), fill=c)
            for i in range(3):
                for j in range(2):
                    wx = x-w*s/2+s*.13+i*s*.20
                    wy = cy+s*(1.08-h)+s*.18+j*s*.30
                    if wy < cy+s*.92:
                        rrs(d, [wx, wy, wx+s*.11, wy+s*.15], int(s*.02), fill=(255,214,130))
        ax, ay = cx+s*.18, cy-s*.92
        d.line([(ax-s*.55, ay-s*.18), (ax+s*.55, ay-s*.18)], fill=(60,50,96), width=max(4,int(s*.07)))
        d.arc([ax-s*.16, ay-s*.20, ax+s*.16, ay+s*.14], 300, 160, fill=accent, width=max(4,int(s*.075)))
        px, py = cx-s*.28, cy+s*.05
        d.line([(ax, ay), (px+s*.10, py-s*.42)], fill=(255,255,255), width=max(3,int(s*.045)))
        d.ellipse([px-s*.19, py-s*.72, px+s*.19, py-s*.34], fill=(255,208,165))
        rrs(d, [px-s*.22, py-s*.40, px+s*.22, py+s*.16], int(s*.08), fill=accent2)
        d.line([(px+s*.12, py-s*.34), (px+s*.10, py-s*.42)], fill=(255,208,165), width=max(4,int(s*.09)))
        d.line([(px-s*.08, py+s*.16), (px-s*.42, py+s*.48)], fill=(50,60,120), width=max(4,int(s*.11)))
        d.line([(px+s*.08, py+s*.16), (px+s*.38, py+s*.40)], fill=(50,60,120), width=max(4,int(s*.11)))
        rrs(d, [px-s*.52, py-s*.28, px-s*.22, py+s*.02], int(s*.05), fill=(214,164,96), outline=(255,255,255), width=max(2,int(s*.03)))
        d.ellipse([cx+s*.86, cy-s*.88, cx+s*1.14, cy-s*.60], fill=(250,240,210))
    elif kind == "gravityfactory":
        # factory hall, worker on ceiling, flip arrows, gear
        rrs(d, [cx-s*1.12, cy+s*.78, cx+s*1.12, cy+s*1.05], int(s*.04), fill=(92,110,140))
        rrs(d, [cx-s*1.12, cy-s*1.05, cx+s*1.12, cy-s*.78], int(s*.04), fill=(92,110,140))
        for i in range(6):
            x = cx-s*1.05+i*s*.38
            d.polygon([(x, cy+s*1.05), (x+s*.18, cy+s*.78), (x+s*.36, cy+s*1.05)], fill=accent if i%2==0 else (40,48,66))
            d.polygon([(x, cy-s*1.05), (x+s*.18, cy-s*.78), (x+s*.36, cy-s*1.05)], fill=accent if i%2==1 else (40,48,66))
        # gear right
        gx, gy = cx+s*.72, cy+s*.05
        for i in range(8):
            a = i/8*math.pi*2
            d.line([(gx+math.cos(a)*s*.20, gy+math.sin(a)*s*.20), (gx+math.cos(a)*s*.36, gy+math.sin(a)*s*.36)], fill=accent2, width=max(4,int(s*.11)))
        d.ellipse([gx-s*.26, gy-s*.26, gx+s*.26, gy+s*.26], fill=accent2)
        d.ellipse([gx-s*.11, gy-s*.11, gx+s*.11, gy+s*.11], fill=(36,52,78))
        # upside-down worker on ceiling
        px = cx-s*.45
        d.ellipse([px-s*.19, cy-s*.30, px+s*.19, cy+s*.08], fill=(255,208,165))
        rrs(d, [px-s*.22, cy-s*.72, px+s*.22, cy-s*.26], int(s*.08), fill=(240,150,60))
        d.line([(px-s*.10, cy-s*.72), (px-s*.24, cy-s*.98)], fill=(50,70,130), width=max(4,int(s*.11)))
        d.line([(px+s*.10, cy-s*.72), (px+s*.30, cy-s*.95)], fill=(50,70,130), width=max(4,int(s*.11)))
        # flip arrows center
        d.polygon([(cx-s*.02, cy-s*.55), (cx+s*.20, cy-s*.28), (cx+s*.07, cy-s*.28), (cx+s*.07, cy+s*.18), (cx-s*.11, cy+s*.18), (cx-s*.11, cy-s*.28), (cx-s*.24, cy-s*.28)], fill=accent)
        d.polygon([(cx+s*.28, cy+s*.55), (cx+s*.06, cy+s*.28), (cx+s*.19, cy+s*.28), (cx+s*.19, cy-s*.18), (cx+s*.37, cy-s*.18), (cx+s*.37, cy+s*.28), (cx+s*.50, cy+s*.28)], fill=(140,240,220))
    elif kind == "hourglassghost":
        # hourglass + ghost twin + switch
        rrs(d, [cx-s*.52, cy-s*1.02, cx+s*.10, cy-s*.82], int(s*.05), fill=(150,104,58))
        rrs(d, [cx-s*.52, cy+s*.62, cx+s*.10, cy+s*.82], int(s*.05), fill=(150,104,58))
        d.polygon([(cx-s*.44, cy-s*.82), (cx+s*.02, cy-s*.82), (cx-s*.21, cy-s*.10)], fill=(220,240,250))
        d.polygon([(cx-s*.44, cy+s*.62), (cx+s*.02, cy+s*.62), (cx-s*.21, cy-s*.10)], fill=(220,240,250))
        d.polygon([(cx-s*.36, cy-s*.82), (cx-s*.06, cy-s*.82), (cx-s*.21, cy-s*.34)], fill=accent)
        d.polygon([(cx-s*.38, cy+s*.62), (cx-s*.04, cy+s*.62), (cx-s*.21, cy+s*.30)], fill=accent)
        d.line([(cx-s*.21, cy-s*.10), (cx-s*.21, cy+s*.34)], fill=accent, width=max(3,int(s*.045)))
        # ghost figure right
        gx = cx+s*.62
        d.ellipse([gx-s*.30, cy-s*.72, gx+s*.30, cy-s*.12], fill=(190,245,235))
        d.polygon([(gx-s*.30, cy-s*.30), (gx+s*.30, cy-s*.30), (gx+s*.30, cy+s*.42), (gx+s*.15, cy+s*.24), (gx, cy+s*.42), (gx-s*.15, cy+s*.24), (gx-s*.30, cy+s*.42)], fill=(190,245,235))
        d.ellipse([gx-s*.17, cy-s*.50, gx-s*.05, cy-s*.36], fill=(40,70,80))
        d.ellipse([gx+s*.05, cy-s*.50, gx+s*.17, cy-s*.36], fill=(40,70,80))
        d.arc([gx-s*.12, cy-s*.38, gx+s*.12, cy-s*.16], 15, 165, fill=(40,70,80), width=max(3,int(s*.045)))
        # switch + gate bars bottom
        rrs(d, [cx-s*.95, cy+s*.86, cx-s*.35, cy+s*1.04], int(s*.05), fill=accent2, outline=(255,255,255), width=max(2,int(s*.03)))
        for i in range(3):
            x = cx+s*.38+i*s*.24
            rrs(d, [x, cy+s*.62, x+s*.13, cy+s*1.05], int(s*.03), fill=(170,150,120))
        d.polygon(star_pts(cx-s*.88, cy-s*.85, s*.13), fill=accent)
    elif kind == "shadowlamp":
        # glowing orb, block, shadow platform, hero standing on shadow
        lx, ly = cx-s*.78, cy-s*.72
        d.ellipse([lx-s*.34, ly-s*.34, lx+s*.34, ly+s*.34], fill=(255,240,180))
        d.ellipse([lx-s*.20, ly-s*.20, lx+s*.20, ly+s*.20], fill=(255,252,230))
        for i in range(8):
            a = i/8*math.pi*2 + .4
            d.line([(lx+math.cos(a)*s*.42, ly+math.sin(a)*s*.42), (lx+math.cos(a)*s*.58, ly+math.sin(a)*s*.58)], fill=accent, width=max(3,int(s*.05)))
        # block center
        rrs(d, [cx-s*.28, cy-s*.42, cx+s*.28, cy+s*.14], int(s*.05), fill=(150,140,190), outline=(255,255,255), width=max(2,int(s*.03)))
        d.line([(cx-s*.28, cy-s*.14), (cx+s*.28, cy-s*.14)], fill=(110,100,160), width=max(3,int(s*.04)))
        d.line([(cx, cy-s*.42), (cx, cy-s*.14)], fill=(110,100,160), width=max(3,int(s*.04)))
        # shadow platform lower-right (offset away from light)
        rrs(d, [cx+s*.18, cy+s*.52, cx+s*1.08, cy+s*.74], int(s*.05), fill=(24,20,52), outline=accent2, width=max(3,int(s*.045)))
        d.line([(cx+s*.28, cy+s*.14), (cx+s*1.08, cy+s*.52)], fill=(24,20,52), width=max(3,int(s*.05)))
        # hero on shadow
        px = cx+s*.62
        d.ellipse([px-s*.17, cy-s*.02, px+s*.17, cy+s*.32], fill=(255,208,165))
        rrs(d, [px-s*.20, cy+s*.30, px+s*.20, cy+s*.52], int(s*.06), fill=accent2)
        # gem top right
        d.polygon([(cx+s*.82, cy-s*.95), (cx+s*1.02, cy-s*.68), (cx+s*.82, cy-s*.34), (cx+s*.62, cy-s*.68)], fill=(140,240,220), outline=(255,255,255))
        rrs(d, [cx-s*1.10, cy+s*.92, cx+s*1.10, cy+s*1.08], int(s*.03), fill=(70,62,120))
    elif kind == "portalpost":
        # two portal rings + parcel + mailbox
        for dx, dy, c in [(-.62,-.25,accent2), (.62,.28,(110,220,255))]:
            x, y = cx+dx*s, cy+dy*s
            for r, cc in [(.46,c), (.34,(255,255,255)), (.23,c)]:
                d.ellipse([x-r*s, y-r*s*1.18, x+r*s, y+r*s*1.18], outline=cc, width=max(3,int(s*.065)))
            d.ellipse([x-s*.10, y-s*.12, x+s*.10, y+s*.12], fill=(30,40,90))
        # parcel flying between
        rrs(d, [cx-s*.24, cy-s*.30, cx+s*.24, cy+s*.18], int(s*.05), fill=(222,172,104), outline=(255,255,255), width=max(2,int(s*.03)))
        d.line([(cx, cy-s*.30), (cx, cy+s*.18)], fill=(170,120,64), width=max(3,int(s*.05)))
        d.line([(cx-s*.24, cy-s*.06), (cx+s*.24, cy-s*.06)], fill=(170,120,64), width=max(3,int(s*.05)))
        d.polygon([(cx+s*.10, cy-s*.24), (cx+s*.20, cy-s*.24), (cx+s*.20, cy-s*.12), (cx+s*.10, cy-s*.12)], fill=(255,120,120))
        # mailbox bottom-left, cap top-right
        rrs(d, [cx-s*.98, cy+s*.52, cx-s*.48, cy+s*.92], int(s*.09), fill=(70,140,220), outline=(255,255,255), width=max(2,int(s*.03)))
        d.arc([cx-s*.98, cy+s*.30, cx-s*.48, cy+s*.74], 180, 360, fill=(70,140,220), width=max(5,int(s*.16)))
        rrs(d, [cx-s*.78, cy+s*.92, cx-s*.68, cy+s*1.08], int(s*.02), fill=(90,70,50))
        d.polygon([(cx+s*.52, cy-s*.88), (cx+s*1.02, cy-s*.88), (cx+s*.88, cy-s*.60), (cx+s*.64, cy-s*.60)], fill=(240,90,90))
        rrs(d, [cx+s*.78, cy-s*.92, cx+s*1.16, cy-s*.80], int(s*.04), fill=(200,60,60))
        d.polygon(star_pts(cx-s*.95, cy-s*.92, s*.12), fill=accent)
    elif kind == "horseshoemagnet":
        # horseshoe magnet + steel ball + rings
        d.arc([cx-s*.72, cy-s*1.02, cx+s*.72, cy+s*.42], 180, 360, fill=(235,70,70), width=max(8,int(s*.34)))
        rrs(d, [cx-s*.89, cy-s*.34, cx-s*.55, cy+s*.34], int(s*.05), fill=(235,70,70))
        rrs(d, [cx+s*.55, cy-s*.34, cx+s*.89, cy+s*.34], int(s*.05), fill=(80,140,245))
        rrs(d, [cx-s*.89, cy+s*.10, cx-s*.55, cy+s*.34], int(s*.04), fill=(245,248,255))
        rrs(d, [cx+s*.55, cy+s*.10, cx+s*.89, cy+s*.34], int(s*.04), fill=(245,248,255))
        d.text((cx-s*.72, cy-s*.10), "N", font=font(max(9,int(s*.34))), fill=(255,255,255), anchor="mm")
        d.text((cx+s*.72, cy-s*.10), "S", font=font(max(9,int(s*.34))), fill=(255,255,255), anchor="mm")
        # field arcs
        for r in (.34, .52):
            d.arc([cx-r*s, cy+s*.05, cx+r*s, cy+s*(.05+r*1.1)], 15, 165, fill=accent, width=max(3,int(s*.045)))
        # steel ball + goal cup + ring
        d.ellipse([cx-s*.26, cy+s*.48, cx+s*.26, cy+s*1.0], fill=(205,215,230), outline=(255,255,255), width=max(3,int(s*.04)))
        d.ellipse([cx-s*.15, cy+s*.58, cx+s*.02, cy+s*.75], fill=(255,255,255))
        d.ellipse([cx+s*.58, cy+s*.62, cx+s*1.02, cy+s*1.06], outline=accent, width=max(4,int(s*.07)))
        d.polygon(star_pts(cx-s*.92, cy+s*.78, s*.14), fill=accent)
        d.polygon(star_pts(cx+s*.95, cy-s*.92, s*.12), fill=accent2)
    elif kind == "beammirror":
        # laser emitter, beam zigzag, mirror, sensor target
        rrs(d, [cx-s*1.05, cy+s*.42, cx-s*.62, cy+s*.86], int(s*.08), fill=(70,84,110), outline=accent2, width=max(3,int(s*.045)))
        d.ellipse([cx-s*.92, cy+s*.52, cx-s*.74, cy+s*.70], fill=accent)
        d.line([(cx-s*.62,cy+s*.61),(cx-s*.05,cy+s*.61),(cx+s*.42,cy-s*.30),(cx+s*.80,cy-s*.30)], fill=accent, width=max(4,int(s*.09)), joint="curve")
        d.line([(cx-s*.62,cy+s*.61),(cx-s*.05,cy+s*.61),(cx+s*.42,cy-s*.30),(cx+s*.80,cy-s*.30)], fill=(255,255,240), width=max(2,int(s*.035)), joint="curve")
        d.line([(cx-s*.28,cy+s*.88),(cx+s*.18,cy+s*.34)], fill=(200,230,255), width=max(5,int(s*.11)))
        d.line([(cx+s*.18,cy-s*.02),(cx+s*.64,cy-s*.56)], fill=(200,230,255), width=max(5,int(s*.11)))
        d.ellipse([cx+s*.68,cy-s*.52,cx+s*1.08,cy-s*.12], outline=accent2, width=max(4,int(s*.07)))
        d.ellipse([cx+s*.80,cy-s*.40,cx+s*.96,cy-s*.24], fill=(120,255,170))
        d.polygon(star_pts(cx-s*.78, cy-s*.72, s*.17), fill=accent)
        d.polygon(star_pts(cx+s*.30, cy+s*.78, s*.13), fill=accent2)
    elif kind == "canyonbridge":
        # canyon cliffs, plank deck, cables, cart
        d.polygon([(cx-s*1.15,cy-s*.05),(cx-s*.55,cy-s*.05),(cx-s*.38,cy+s*1.02),(cx-s*1.15,cy+s*1.02)], fill=(176,102,64))
        d.polygon([(cx+s*.55,cy-s*.05),(cx+s*1.15,cy-s*.05),(cx+s*1.15,cy+s*1.02),(cx+s*.38,cy+s*1.02)], fill=(160,90,56))
        for i in range(5):
            x=cx-s*.55+i*s*.275
            rrs(d, [x, cy-s*.16, x+s*.25, cy-s*.02], int(s*.03), fill=(196,140,80), outline=(120,76,40), width=max(2,int(s*.03)))
        d.line([(cx-s*.62,cy-s*.85),(cx,cy-s*.14),(cx+s*.62,cy-s*.85)], fill=accent2, width=max(3,int(s*.05)))
        for dx in (-.62,.62):
            d.line([(cx+dx*s,cy-s*.85),(cx+dx*s,cy-s*.05)], fill=(120,76,40), width=max(4,int(s*.07)))
        rrs(d, [cx-s*.30, cy-s*.58, cx+s*.30, cy-s*.24], int(s*.06), fill=(220,90,70), outline=(255,255,255), width=max(2,int(s*.035)))
        for dx in (-.17,.17):
            d.ellipse([cx+dx*s-s*.10,cy-s*.28,cx+dx*s+s*.10,cy-s*.08], fill=(50,50,60))
        d.ellipse([cx-s*.14,cy-s*.86,cx+s*.14,cy-s*.58], fill=accent)
    elif kind == "harborcrane":
        # crane mast+jib, hook cable, container, ship hull, waves
        d.line([(cx-s*.72,cy+s*.55),(cx-s*.72,cy-s*.95)], fill=accent, width=max(6,int(s*.12)))
        d.line([(cx-s*.95,cy-s*.95),(cx+s*.95,cy-s*.95)], fill=accent, width=max(6,int(s*.12)))
        d.line([(cx-s*.72,cy-s*.95),(cx+s*.55,cy-s*.95)], fill=(255,255,255), width=max(2,int(s*.04)))
        for i in range(4):
            y=cy-s*.80+i*s*.36
            d.line([(cx-s*.90,y),(cx-s*.54,y+s*.30)], fill=accent, width=max(3,int(s*.05)))
        d.line([(cx+s*.42,cy-s*.95),(cx+s*.42,cy-s*.38)], fill=(240,248,255), width=max(3,int(s*.045)))
        rrs(d, [cx+s*.08, cy-s*.38, cx+s*.78, cy+s*.06], int(s*.05), fill=(230,96,70), outline=(255,255,255), width=max(2,int(s*.035)))
        for i in range(4):
            x=cx+s*.18+i*s*.16
            d.line([(x,cy-s*.34),(x,cy+s*.02)], fill=(170,60,44), width=max(2,int(s*.035)))
        d.polygon([(cx-s*.55,cy+s*.55),(cx+s*1.0,cy+s*.55),(cx+s*.82,cy+s*.92),(cx-s*.35,cy+s*.92)], fill=(52,84,130))
        for i in range(3):
            x=cx-s*1.0+i*s*.72
            d.arc([x,cy+s*.78,x+s*.55,cy+s*1.08], 180, 360, fill=accent2, width=max(3,int(s*.055)))
    elif kind == "seesawring":
        # seesaw plank, fulcrum, weight, performer arc, rings
        d.polygon([(cx-s*.28,cy+s*.92),(cx+s*.28,cy+s*.92),(cx,cy+s*.42)], fill=(150,96,52))
        d.line([(cx-s*1.02,cy+s*.62),(cx+s*.95,cy+s*.18)], fill=accent, width=max(7,int(s*.14)))
        rrs(d, [cx-s*1.08, cy+s*.18, cx-s*.66, cy+s*.60], int(s*.07), fill=(90,100,120), outline=(255,255,255), width=max(2,int(s*.035)))
        d.text((cx-s*.87,cy+s*.40), "9", font=font(max(9,int(s*.34))), fill=(255,255,255), anchor="mm")
        d.arc([cx-s*.55,cy-s*1.05,cx+s*.95,cy+s*.35], 200, 345, fill=accent2, width=max(3,int(s*.045)))
        for dx,dy in [(-.05,-.78),(.55,-.62)]:
            d.ellipse([cx+dx*s-s*.24,cy+dy*s-s*.24,cx+dx*s+s*.24,cy+dy*s+s*.24], outline=accent, width=max(4,int(s*.07)))
        d.ellipse([cx+s*.80,cy-s*.42,cx+s*1.04,cy-s*.18], fill=(255,190,150))
        d.line([(cx+s*.92,cy-s*.18),(cx+s*.88,cy+s*.10)], fill=(230,80,120), width=max(5,int(s*.09)))
        d.line([(cx+s*.88,cy+s*.10),(cx+s*.66,cy+s*.26)], fill=(230,80,120), width=max(4,int(s*.07)))
        d.line([(cx+s*.88,cy+s*.10),(cx+s*1.08,cy+s*.24)], fill=(230,80,120), width=max(4,int(s*.07)))
    elif kind == "belltower":
        # tower, arched window, bell, clapper swing arc
        rrs(d, [cx-s*.58, cy-s*1.02, cx+s*.58, cy+s*1.02], int(s*.08), fill=(150,128,104), outline=accent, width=max(3,int(s*.045)))
        d.polygon([(cx-s*.72,cy-s*.98),(cx+s*.72,cy-s*.98),(cx,cy-s*1.28)], fill=(190,80,70))
        rrs(d, [cx-s*.36, cy-s*.78, cx+s*.36, cy+s*.18], int(s*.30), fill=(40,34,60))
        d.polygon([(cx-s*.24,cy-s*.62),(cx+s*.24,cy-s*.62),(cx+s*.34,cy+s*.02),(cx-s*.34,cy+s*.02)], fill=accent)
        d.ellipse([cx-s*.38,cy-s*.06,cx+s*.38,cy+s*.12], fill=lerp_c(accent,(0,0,0),.15))
        d.line([(cx,cy+s*.10),(cx+s*.30,cy+s*.44)], fill=(240,248,255), width=max(3,int(s*.05)))
        d.ellipse([cx+s*.20,cy+s*.36,cx+s*.42,cy+s*.58], fill=accent2)
        d.arc([cx-s*.55,cy-s*.02,cx+s*.55,cy+s*.72], 25, 155, fill=accent2, width=max(3,int(s*.04)))
        rrs(d, [cx-s*.20, cy+s*.52, cx+s*.20, cy+s*.92], int(s*.16), fill=(70,54,40))
        for dx,dy in [(-.92,-.85),(.92,-.70)]:
            d.polygon(star_pts(cx+dx*s,cy+dy*s,s*.14), fill=accent)
    elif kind == "ropecrate":
        # rope from top, swinging crate, landing zone, survivor flags
        d.line([(cx-s*.15,cy-s*1.15),(cx+s*.28,cy-s*.30)], fill=(220,190,140), width=max(4,int(s*.07)))
        d.ellipse([cx-s*.26,cy-s*1.24,cx-s*.04,cy-s*1.02], outline=accent2, width=max(3,int(s*.05)))
        rrs(d, [cx-s*.08, cy-s*.30, cx+s*.66, cy+s*.42], int(s*.06), fill=(196,140,80), outline=(120,76,40), width=max(3,int(s*.05)))
        d.line([(cx-s*.08,cy-s*.30),(cx+s*.66,cy+s*.42)], fill=(150,100,52), width=max(3,int(s*.05)))
        d.line([(cx+s*.66,cy-s*.30),(cx-s*.08,cy+s*.42)], fill=(150,100,52), width=max(3,int(s*.05)))
        d.ellipse([cx+s*.14,cy-s*.06,cx+s*.44,cy+s*.20], fill=accent)
        d.arc([cx-s*.75,cy-s*.55,cx+s*.95,cy+s*.75], 35, 145, fill=accent2, width=max(3,int(s*.04)))
        rrs(d, [cx-s*.85, cy+s*.78, cx+s*.85, cy+s*.98], int(s*.06), fill=(90,200,120))
        for dx in (-.85,.85):
            d.line([(cx+dx*s,cy+s*.78),(cx+dx*s,cy+s*.42)], fill=(255,255,255), width=max(3,int(s*.045)))
            d.polygon([(cx+dx*s,cy+s*.42),(cx+dx*s+s*.30*(1 if dx<0 else -1),cy+s*.52),(cx+dx*s,cy+s*.62)], fill=(235,80,90))
    elif kind == "pinpullhouse":
        # house chambers, pins, water, lava, hero
        rrs(d, [cx-s*.82, cy-s*.62, cx+s*.82, cy+s*1.0], int(s*.08), fill=(240,232,216), outline=accent, width=max(3,int(s*.05)))
        d.polygon([(cx-s*.95,cy-s*.60),(cx+s*.95,cy-s*.60),(cx,cy-s*1.12)], fill=(190,80,70))
        rrs(d, [cx-s*.70, cy-s*.48, cx-s*.06, cy+s*.02], int(s*.05), fill=(90,190,250))
        rrs(d, [cx+s*.06, cy-s*.48, cx+s*.70, cy+s*.02], int(s*.05), fill=(245,110,50))
        d.line([(cx-s*.95,cy+s*.08),(cx+s*.30,cy+s*.08)], fill=(150,160,175), width=max(6,int(s*.10)))
        d.ellipse([cx-s*1.08,cy-s*.02,cx-s*.88,cy+s*.18], fill=accent)
        d.line([(cx+s*.95,cy+s*.30),(cx-s*.10,cy+s*.30)], fill=(150,160,175), width=max(6,int(s*.10)))
        d.ellipse([cx+s*.88,cy+s*.20,cx+s*1.08,cy+s*.40], fill=accent2)
        d.ellipse([cx-s*.22,cy+s*.52,cx+s*.22,cy+s*.96], fill=(255,196,150))
        d.arc([cx-s*.22,cy+s*.46,cx+s*.22,cy+s*.86], 180, 360, fill=(90,60,40), width=max(5,int(s*.12)))
        d.ellipse([cx-s*.10,cy+s*.70,cx-s*.02,cy+s*.78], fill=(40,34,30))
        d.ellipse([cx+s*.04,cy+s*.70,cx+s*.12,cy+s*.78], fill=(40,34,30))
    elif kind == "screwbolt":
        # plate, bolts, screwdriver diagonal
        rrs(d, [cx-s*.85, cy-s*.55, cx+s*.55, cy+s*.85], int(s*.10), fill=(120,150,175), outline=accent2, width=max(3,int(s*.05)))
        for dx,dy in [(-.58,-.28),(.28,-.28),(-.58,.58),(.28,.58)]:
            d.ellipse([cx+dx*s-s*.17,cy+dy*s-s*.17,cx+dx*s+s*.17,cy+dy*s+s*.17], fill=(205,215,230), outline=(90,105,125), width=max(2,int(s*.035)))
            d.line([(cx+dx*s-s*.11,cy+dy*s),(cx+dx*s+s*.11,cy+dy*s)], fill=(90,105,125), width=max(3,int(s*.05)))
            d.line([(cx+dx*s,cy+dy*s-s*.11),(cx+dx*s,cy+dy*s+s*.11)], fill=(90,105,125), width=max(3,int(s*.05)))
        d.line([(cx+s*.28,cy-s*.28),(cx+s*.78,cy-s*.78)], fill=(205,215,230), width=max(6,int(s*.11)))
        d.line([(cx+s*.66,cy-s*.66),(cx+s*1.02,cy-s*1.02)], fill=(230,80,70), width=max(10,int(s*.20)))
        d.polygon(star_pts(cx-s*.85,cy+s*.92,s*.14), fill=accent)
    elif kind == "knotrope":
        # tangled ropes between knot nodes
        pts=[(-.72,-.55),(.10,-.85),(.78,-.35),(-.35,.05),(.45,.30),(-.78,.72),(.15,.85),(.85,.68)]
        edges=[(0,4),(1,5),(2,3),(3,7),(4,6),(0,7),(1,4),(2,6)]
        cols=[accent,accent2,(255,150,170),(150,220,255)]
        for i,(a,b) in enumerate(edges):
            d.line([(cx+pts[a][0]*s,cy+pts[a][1]*s),(cx+pts[b][0]*s,cy+pts[b][1]*s)], fill=cols[i%4], width=max(4,int(s*.075)))
        for dx,dy in pts:
            d.ellipse([cx+dx*s-s*.16,cy+dy*s-s*.16,cx+dx*s+s*.16,cy+dy*s+s*.16], fill=(245,240,225), outline=(120,90,60), width=max(3,int(s*.045)))
            d.ellipse([cx+dx*s-s*.05,cy+dy*s-s*.05,cx+dx*s+s*.05,cy+dy*s+s*.05], fill=(120,90,60))
    elif kind == "circuitlamp":
        # board traces, battery, glowing lamp, chip
        rrs(d, [cx-s*1.02, cy-s*.88, cx+s*1.02, cy+s*.92], int(s*.10), fill=(24,92,72), outline=accent2, width=max(3,int(s*.05)))
        d.line([(cx-s*.72,cy+s*.55),(cx-s*.72,cy-s*.10),(cx+s*.05,cy-s*.10),(cx+s*.05,cy-s*.48),(cx+s*.52,cy-s*.48)], fill=accent, width=max(4,int(s*.07)), joint="curve")
        d.line([(cx-s*.72,cy+s*.55),(cx+s*.30,cy+s*.55),(cx+s*.30,cy+s*.05)], fill=accent, width=max(4,int(s*.07)), joint="curve")
        rrs(d, [cx-s*.92, cy+s*.42, cx-s*.52, cy+s*.78], int(s*.05), fill=(60,70,90), outline=(255,255,255), width=max(2,int(s*.035)))
        d.text((cx-s*.72,cy+s*.60), "+", font=font(max(9,int(s*.30))), fill=accent, anchor="mm")
        d.ellipse([cx+s*.48,cy-s*.82,cx+s*.94,cy-s*.36], fill=(255,240,170), outline=accent, width=max(3,int(s*.05)))
        d.line([(cx+s*.62,cy-s*.36),(cx+s*.80,cy-s*.36),(cx+s*.76,cy-s*.18),(cx+s*.66,cy-s*.18)], fill=(150,160,175), width=max(3,int(s*.05)))
        for ang in (-50,-20,10,40):
            import math as _m
            x1=cx+s*.71+_m.cos(_m.radians(ang-90))*s*.34; y1=cy-s*.59+_m.sin(_m.radians(ang-90))*s*.34
            x2=cx+s*.71+_m.cos(_m.radians(ang-90))*s*.48; y2=cy-s*.59+_m.sin(_m.radians(ang-90))*s*.48
            d.line([(x1,y1),(x2,y2)], fill=accent, width=max(3,int(s*.045)))
        rrs(d, [cx+s*.08, cy+s*.28, cx+s*.62, cy+s*.72], int(s*.05), fill=(36,44,60), outline=accent2, width=max(2,int(s*.035)))
        for i in range(3):
            x=cx+s*.18+i*s*.16
            d.line([(x,cy+s*.72),(x,cy+s*.86)], fill=(205,215,230), width=max(3,int(s*.04)))
    elif kind == "waterjugs":
        # two jugs with water levels + droplet
        for dx,cap,fill in [(-.55,.95,.62),(.55,.72,.34)]:
            x=cx+dx*s; w=s*.62; h=s*cap*1.5; top=cy+s*.85-h
            rrs(d,[x-w/2,top,x+w/2,cy+s*.85],int(s*.10),fill=(225,242,252),outline=accent,width=max(3,int(s*.05)))
            fh=h*fill
            rrs(d,[x-w/2+s*.05,cy+s*.85-fh,x+w/2-s*.05,cy+s*.80],int(s*.07),fill=(70,170,240))
            d.line([(x-w/2,top+s*.16),(x+w/2,top+s*.16)],fill=accent,width=max(3,int(s*.05)))
        d.polygon([(cx,cy-s*1.0),(cx-s*.17,cy-s*.62),(cx+s*.17,cy-s*.62)],fill=accent2)
        d.ellipse([cx-s*.17,cy-s*.80,cx+s*.17,cy-s*.46],fill=accent2)
        d.polygon(star_pts(cx+s*.92,cy-s*.88,s*.15),fill=accent)
    elif kind == "sandbottles":
        cols=[(240,90,110),(250,180,80),(90,200,230),(140,230,150)]
        for i,dx in enumerate([-.66,0,.66]):
            x=cx+dx*s; w=s*.52; top=cy-s*.78; bot=cy+s*.88
            rrs(d,[x-w/2,top,x+w/2,bot],int(s*.09),fill=(240,240,248),outline=accent,width=max(3,int(s*.045)))
            for j in range(3):
                y1=bot-(j+1)*(bot-top)*.27; y2=bot-j*(bot-top)*.27
                d.rectangle([x-w/2+s*.04,y1,x+w/2-s*.04,y2-s*.02],fill=cols[(i+j)%4])
            d.rectangle([x-w*.22,top-s*.16,x+w*.22,top],fill=(120,90,60))
        d.polygon(star_pts(cx-s*.95,cy-s*.9,s*.14),fill=accent2)
    elif kind == "dominochain":
        import math as _m
        for i in range(5):
            x=cx+(i-2)*s*.42; ang=_m.radians(-38+i*16)
            h=s*.95; w=s*.30
            pts=[]
            for px,py in [(-w/2,0),(w/2,0),(w/2,-h),(-w/2,-h)]:
                rx=px*_m.cos(ang)-py*_m.sin(ang); ry=px*_m.sin(ang)+py*_m.cos(ang)
                pts.append((x+rx,cy+s*.78+ry))
            d.polygon(pts,fill=[accent,accent2,(255,170,110),(160,230,190),(190,180,255)][i],outline=(40,40,70))
            d.ellipse([x-s*.06,cy+s*.78-h*.62-s*.06,x+s*.06,cy+s*.78-h*.62+s*.06],fill=(40,40,70))
        d.line([(cx-s*1.05,cy+s*.86),(cx+s*1.05,cy+s*.86)],fill=accent,width=max(4,int(s*.06)))
        d.polygon(star_pts(cx+s*.95,cy-s*.85,s*.17),fill=accent)
    elif kind == "balancescale":
        d.line([(cx,cy-s*.95),(cx,cy+s*.62)],fill=(150,105,55),width=max(5,int(s*.09)))
        d.line([(cx-s*.88,cy-s*.72),(cx+s*.88,cy-s*.58)],fill=(190,140,70),width=max(5,int(s*.08)))
        d.ellipse([cx-s*.13,cy-s*1.06,cx+s*.13,cy-s*.80],fill=accent,outline=(150,105,55),width=max(3,int(s*.04)))
        for dx,dy in [(-.88,-.72),(.88,-.58)]:
            x=cx+dx*s; y=cy+dy*s
            d.line([(x,y),(x-s*.30,y+s*.52)],fill=(220,200,160),width=max(3,int(s*.04)))
            d.line([(x,y),(x+s*.30,y+s*.52)],fill=(220,200,160),width=max(3,int(s*.04)))
            d.arc([x-s*.34,y+s*.30,x+s*.34,y+s*.82],0,180,fill=accent,width=max(5,int(s*.09)))
            for k in range(3):
                d.ellipse([x+(k-1)*s*.20-s*.11,y+s*.34-s*.11,x+(k-1)*s*.20+s*.11,y+s*.34+s*.11],fill=(255,215,90),outline=(180,140,50),width=max(2,int(s*.03)))
        rrs(d,[cx-s*.42,cy+s*.62,cx+s*.42,cy+s*.88],int(s*.06),fill=(150,105,55))
    elif kind == "elevatortower":
        rrs(d,[cx-s*.78,cy-s*1.0,cx+s*.78,cy+s*.95],int(s*.07),fill=(96,116,150),outline=accent,width=max(3,int(s*.05)))
        for r in range(4):
            for c in range(2):
                x=cx-s*.62+c*s*.78; y=cy-s*.82+r*s*.44
                rrs(d,[x,y,x+s*.40,y+s*.30],int(s*.04),fill=accent2 if (r+c)%3 else (255,240,190))
        rrs(d,[cx-s*.20,cy-s*.30,cx+s*.20,cy+s*.42],int(s*.05),fill=accent,outline=(90,70,30),width=max(3,int(s*.045)))
        d.line([(cx,cy-s*.30),(cx,cy+s*.42)],fill=(90,70,30),width=max(3,int(s*.04)))
        d.polygon([(cx-s*.14,cy-s*.62),(cx+s*.14,cy-s*.62),(cx,cy-s*.86)],fill=accent2)
        d.polygon([(cx-s*.14,cy+s*.62),(cx+s*.14,cy+s*.62),(cx,cy+s*.86)],fill=accent2)
    elif kind == "runwayplane":
        d.polygon([(cx-s*1.05,cy+s*.92),(cx+s*1.05,cy+s*.92),(cx+s*.42,cy+s*.18),(cx-s*.42,cy+s*.18)],fill=(58,66,80))
        for i in range(4):
            y=cy+s*(.30+i*.17); w=s*(.05+i*.035)
            d.rectangle([cx-w/2,y,cx+w/2,y+s*.09],fill=(255,255,255))
        d.line([(cx-s*.95,cy+s*.90),(cx-s*.40,cy+s*.20)],fill=accent,width=max(4,int(s*.06)))
        d.line([(cx+s*.95,cy+s*.90),(cx+s*.40,cy+s*.20)],fill=accent,width=max(4,int(s*.06)))
        # plane silhouette
        d.polygon([(cx,cy-s*1.02),(cx+s*.16,cy-s*.30),(cx+s*.88,cy+s*.02),(cx+s*.88,cy+s*.20),(cx+s*.18,cy+s*.02),(cx+s*.18,cy+s*.30),(cx+s*.44,cy+s*.52),(cx+s*.44,cy+s*.66),(cx,cy+s*.52),(cx-s*.44,cy+s*.66),(cx-s*.44,cy+s*.52),(cx-s*.18,cy+s*.30),(cx-s*.18,cy+s*.02),(cx-s*.88,cy+s*.20),(cx-s*.88,cy+s*.02),(cx-s*.16,cy-s*.30)],fill=(245,248,252),outline=accent2)
        d.ellipse([cx-s*.09,cy-s*.78,cx+s*.09,cy-s*.52],fill=accent2)
    elif kind == "trainswitch":
        # tracks splitting to two platforms + train
        for dy in (-.28,.42):
            d.line([(cx-s*1.05,cy+s*.62),(cx-s*.10,cy+s*.62),(cx+s*.72,cy+dy*s)],fill=(170,180,195),width=max(5,int(s*.08)))
            d.line([(cx-s*1.05,cy+s*.80),(cx-s*.10,cy+s*.80),(cx+s*.72,cy+dy*s+s*.18)],fill=(170,180,195),width=max(5,int(s*.08)))
        for i in range(6):
            x=cx-s*1.0+i*s*.34
            d.line([(x,cy+s*.56),(x,cy+s*.86)],fill=(130,95,60),width=max(4,int(s*.06)))
        rrs(d,[cx-s*1.02,cy-s*.62,cx-s*.18,cy+s*.44],int(s*.10),fill=accent,outline=(70,60,40),width=max(3,int(s*.05)))
        rrs(d,[cx-s*.92,cy-s*.48,cx-s*.30,cy-s*.02],int(s*.06),fill=(190,230,250))
        d.ellipse([cx-s*.88,cy+s*.10,cx-s*.64,cy+s*.34],fill=(255,250,210),outline=(70,60,40),width=max(2,int(s*.03)))
        d.ellipse([cx-s*.52,cy+s*.10,cx-s*.28,cy+s*.34],fill=(255,250,210),outline=(70,60,40),width=max(2,int(s*.03)))
        d.ellipse([cx-s*.12,cy+s*.44,cx+s*.14,cy+s*.70],fill=accent2,outline=(40,70,60),width=max(3,int(s*.04)))
        d.line([(cx+s*.01,cy+s*.57),(cx+s*.30,cy+s*.18)],fill=accent2,width=max(5,int(s*.08)))
        d.ellipse([cx+s*.24,cy+s*.08,cx+s*.40,cy+s*.24],fill=(240,90,80))
        for dx,dy,col in [(.86,-.28,accent),(.86,.42,accent2)]:
            rrs(d,[cx+dx*s-s*.16,cy+dy*s-s*.30,cx+dx*s+s*.16,cy+dy*s+s*.30],int(s*.05),fill=col)
    elif kind == "hosefire":
        # building with flames + water arc
        rrs(d,[cx+s*.18,cy-s*.95,cx+s*1.0,cy+s*.92],int(s*.05),fill=(110,86,96),outline=accent,width=max(3,int(s*.045)))
        for r in range(3):
            for c in range(2):
                x=cx+s*.34+c*s*.36; y=cy-s*.76+r*s*.56
                rrs(d,[x,y,x+s*.24,y+s*.36],int(s*.03),fill=(255,214,120) if (r+c)%2 else (90,70,84))
        for dx,dy in [(.46,-.58),(.82,-.02),(.46,.54)]:
            x=cx+dx*s; y=cy+dy*s
            d.polygon([(x,y-s*.34),(x-s*.17,y+s*.10),(x+s*.17,y+s*.10)],fill=(255,120,50))
            d.polygon([(x,y-s*.16),(x-s*.09,y+s*.10),(x+s*.09,y+s*.10)],fill=(255,205,90))
        import math as _m
        for i in range(14):
            t=i/13.0
            x=cx-s*.92+t*s*1.55; y=cy+s*.78-_m.sin(t*_m.pi)*s*1.05
            r=s*(.045+.05*t)
            d.ellipse([x-r,y-r,x+r,y+r],fill=accent2)
        d.line([(cx-s*1.02,cy+s*.92),(cx-s*.72,cy+s*.62)],fill=(200,60,50),width=max(8,int(s*.15)))
        d.line([(cx-s*.80,cy+s*.70),(cx-s*.62,cy+s*.52)],fill=(240,200,90),width=max(6,int(s*.10)))
    elif kind == "snowplow":
        d.rectangle([cx-s*1.05,cy+s*.55,cx+s*1.05,cy+s*.95],fill=(245,250,255))
        rrs(d,[cx-s*.62,cy-s*.28,cx+s*.30,cy+s*.52],int(s*.09),fill=(240,150,50),outline=(120,80,30),width=max(3,int(s*.05)))
        rrs(d,[cx-s*.52,cy-s*.72,cx-s*.02,cy-s*.24],int(s*.07),fill=(240,150,50),outline=(120,80,30),width=max(3,int(s*.05)))
        rrs(d,[cx-s*.44,cy-s*.64,cx-s*.10,cy-s*.32],int(s*.04),fill=(190,230,250))
        d.polygon([(cx+s*.38,cy+s*.62),(cx+s*.92,cy-s*.02),(cx+s*.92,cy+s*.62)],fill=(200,210,225),outline=accent2)
        for dx in (-.40,.08):
            d.ellipse([cx+dx*s-s*.19,cy+s*.36,cx+dx*s+s*.19,cy+s*.74],fill=(45,50,62),outline=(200,210,225),width=max(3,int(s*.045)))
            d.ellipse([cx+dx*s-s*.07,cy+s*.48,cx+dx*s+s*.07,cy+s*.62],fill=(200,210,225))
        for dx,dy in [(-.9,-.8),(-.35,-1.0),(.35,-.85),(.9,-.55),(-.75,-.25),(.75,-1.0)]:
            x=cx+dx*s; y=cy+dy*s; r=s*.11
            for ang in (0,60,120):
                import math as _m
                d.line([(x-_m.cos(_m.radians(ang))*r,y-_m.sin(_m.radians(ang))*r),(x+_m.cos(_m.radians(ang))*r,y+_m.sin(_m.radians(ang))*r)],fill=(255,255,255),width=max(3,int(s*.04)))
    elif kind == "recyclebins":
        cols=[(90,200,240),(250,220,120),(190,200,215),(140,230,150)]
        labels=["GLASS","PAPER","METAL","FOOD"]
        for i in range(4):
            x=cx+(i-1.5)*s*.52; w=s*.46; top=cy-s*.10; bot=cy+s*.88
            d.polygon([(x-w/2,top),(x+w/2,top),(x+w*.40,bot),(x-w*.40,bot)],fill=cols[i],outline=(40,70,55))
            d.rectangle([x-w*.56,top-s*.13,x+w*.56,top],fill=(60,80,70))
            # recycle-ish triangle arrows
            d.polygon([(x,top+s*.22),(x-s*.13,top+s*.46),(x+s*.13,top+s*.46)],outline=(255,255,255),width=max(3,int(s*.04)))
        # conveyor items above
        d.line([(cx-s*1.05,cy-s*.42),(cx+s*1.05,cy-s*.42)],fill=(90,100,110),width=max(6,int(s*.09)))
        d.ellipse([cx-s*.86,cy-s*.86,cx-s*.58,cy-s*.46],fill=(120,220,250),outline=(60,140,180),width=max(3,int(s*.04)))
        rrs(d,[cx-s*.34,cy-s*.84,cx-s*.02,cy-s*.48],int(s*.03),fill=(250,248,240),outline=(170,170,160),width=max(2,int(s*.03)))
        d.ellipse([cx+s*.20,cy-s*.84,cx+s*.50,cy-s*.48],fill=(200,210,225),outline=(130,140,155),width=max(3,int(s*.04)))
        d.ellipse([cx+s*.66,cy-s*.80,cx+s*.94,cy-s*.48],fill=(240,90,90))
        d.ellipse([cx+s*.76,cy-s*.94,cx+s*.98,cy-s*.76],fill=(110,200,120))
    elif kind == "forklift":
        # crate on forks + mast + body
        rrs(d,[cx+s*.28,cy-s*.78,cx+s*.92,cy-s*.14],int(s*.05),fill=(196,140,80),outline=(120,80,40),width=max(3,int(s*.045)))
        d.line([(cx+s*.28,cy-s*.46),(cx+s*.92,cy-s*.46)],fill=(150,100,55),width=max(3,int(s*.05)))
        d.line([(cx+s*.60,cy-s*.78),(cx+s*.60,cy-s*.14)],fill=(150,100,55),width=max(3,int(s*.05)))
        d.rectangle([cx+s*.16,cy-s*.95,cx+s*.28,cy+s*.55],fill=(70,78,92))
        d.rectangle([cx+s*.16,cy-s*.06,cx+s*.98,cy+s*.06],fill=(70,78,92))
        rrs(d,[cx-s*.95,cy-s*.05,cx+s*.18,cy+s*.55],int(s*.10),fill=accent,outline=(120,84,30),width=max(3,int(s*.045)))
        d.line([(cx-s*.72,cy-s*.05),(cx-s*.72,cy-s*.62)],fill=(70,78,92),width=max(5,int(s*.08)))
        d.line([(cx-s*.08,cy-s*.05),(cx-s*.08,cy-s*.62)],fill=(70,78,92),width=max(5,int(s*.08)))
        d.line([(cx-s*.80,cy-s*.62),(cx+s*.02,cy-s*.62)],fill=(70,78,92),width=max(6,int(s*.09)))
        rrs(d,[cx-s*.58,cy-s*.52,cx-s*.22,cy-s*.08],int(s*.05),fill=(170,225,250))
        for dx,r in [(-.62,.24),(.02,.20)]:
            d.ellipse([cx+dx*s-r*s,cy+s*.55-r*s,cx+dx*s+r*s,cy+s*.55+r*s],fill=(42,46,56),outline=(200,210,225),width=max(3,int(s*.04)))
            d.ellipse([cx+dx*s-s*.07,cy+s*.48,cx+dx*s+s*.07,cy+s*.62],fill=(200,210,225))
        d.line([(cx-s*1.05,cy+s*.86),(cx+s*1.05,cy+s*.86)],fill=accent2,width=max(4,int(s*.06)))
    elif kind == "taxicab":
        rrs(d,[cx-s*.42,cy-s*.72,cx+s*.42,cy-s*.18],int(s*.14),fill=accent,outline=(120,84,20),width=max(3,int(s*.045)))
        rrs(d,[cx-s*.30,cy-s*.62,cx-s*.04,cy-s*.26],int(s*.05),fill=(170,225,250))
        rrs(d,[cx+s*.06,cy-s*.62,cx+s*.32,cy-s*.26],int(s*.05),fill=(170,225,250))
        rrs(d,[cx-s*1.02,cy-s*.22,cx+s*1.02,cy+s*.42],int(s*.14),fill=accent,outline=(120,84,20),width=max(3,int(s*.045)))
        for i in range(8):
            x=cx-s*.96+i*s*.24
            d.rectangle([x,cy+s*.08,x+s*.12,cy+s*.22],fill=(40,40,48) if i%2 else (250,250,250))
            d.rectangle([x+s*.12,cy+s*.22,x+s*.24,cy+s*.36],fill=(40,40,48) if i%2 else (250,250,250))
        rrs(d,[cx-s*.30,cy-s*1.02,cx+s*.30,cy-s*.74],int(s*.05),fill=(250,250,250),outline=(120,84,20),width=max(3,int(s*.04)))
        d.text((cx,cy-s*.88),"TAXI",font=font(max(10,int(s*.22))),fill=(40,40,48),anchor="mm")
        d.ellipse([cx+s*.80,cy-s*.12,cx+s*.98,cy+s*.08],fill=(255,250,200),outline=(160,120,40),width=max(2,int(s*.03)))
        for dx in (-.62,.62):
            d.ellipse([cx+dx*s-s*.22,cy+s*.30,cx+dx*s+s*.22,cy+s*.74],fill=(42,46,56),outline=(210,218,230),width=max(3,int(s*.04)))
            d.ellipse([cx+dx*s-s*.08,cy+s*.44,cx+dx*s+s*.08,cy+s*.60],fill=(210,218,230))
        d.line([(cx-s*1.08,cy+s*.88),(cx+s*1.08,cy+s*.88)],fill=accent2,width=max(4,int(s*.06)))
    elif kind == "pizzamap":
        # folded map + route + pizza pin
        d.polygon([(cx-s*1.02,cy-s*.55),(cx-s*.34,cy-s*.78),(cx-s*.34,cy+s*.72),(cx-s*1.02,cy+s*.92)],fill=(246,238,214),outline=(170,150,110))
        d.polygon([(cx-s*.34,cy-s*.78),(cx+s*.34,cy-s*.55),(cx+s*.34,cy+s*.92),(cx-s*.34,cy+s*.72)],fill=(238,228,196),outline=(170,150,110))
        d.polygon([(cx+s*.34,cy-s*.55),(cx+s*1.02,cy-s*.78),(cx+s*1.02,cy+s*.72),(cx+s*.34,cy+s*.92)],fill=(246,238,214),outline=(170,150,110))
        pts=[(cx-s*.78,cy+s*.55),(cx-s*.40,cy+s*.05),(cx+s*.05,cy+s*.42),(cx+s*.42,cy-s*.05),(cx+s*.76,cy+s*.30)]
        for i in range(len(pts)-1):
            for t in [0.15,0.4,0.65,0.9]:
                x=pts[i][0]+(pts[i+1][0]-pts[i][0])*t; y=pts[i][1]+(pts[i+1][1]-pts[i][1])*t
                d.ellipse([x-s*.045,y-s*.045,x+s*.045,y+s*.045],fill=(220,70,60))
        for (x,y) in pts:
            d.ellipse([x-s*.09,y-s*.09,x+s*.09,y+s*.09],fill=accent2,outline=(60,110,80),width=max(2,int(s*.03)))
        # pizza
        d.ellipse([cx-s*.52,cy-s*1.12,cx+s*.52,cy-s*.08],fill=(244,196,110),outline=(190,130,60),width=max(4,int(s*.06)))
        d.ellipse([cx-s*.42,cy-s*1.02,cx+s*.42,cy-s*.18],fill=(250,220,130))
        for dx,dy in [(-.22,-.78),(.18,-.88),(0,-.45),(-.25,-.35),(.26,-.40)]:
            d.ellipse([cx+dx*s-s*.11,cy+dy*s-s*.11,cx+dx*s+s*.11,cy+dy*s+s*.11],fill=(205,60,55),outline=(160,40,40),width=max(2,int(s*.025)))
        d.polygon([(cx,cy-s*.02),(cx-s*.14,cy-s*.30),(cx+s*.14,cy-s*.30)],fill=(220,70,60))
    elif kind == "dronedelivery":
        # building + balcony
        rrs(d,[cx+s*.30,cy-s*.10,cx+s*1.05,cy+s*.98],int(s*.04),fill=(96,110,140),outline=accent2,width=max(3,int(s*.04)))
        for r in range(3):
            for c in range(2):
                x=cx+s*.44+c*s*.34; y=cy+s*.04+r*s*.30
                rrs(d,[x,y,x+s*.22,y+s*.20],int(s*.03),fill=(255,238,170) if (r+c)%2 else (150,200,235))
        d.rectangle([cx+s*.18,cy+s*.30,cx+s*.62,cy+s*.40],fill=accent)
        # drone
        for dx in (-.78,-.28,.28,.78):
            x=cx+dx*s
            d.ellipse([x-s*.30,cy-s*.92,x+s*.30,cy-s*.72],outline=(220,235,250),width=max(3,int(s*.045)))
            d.line([(x,cy-s*.82),(cx,cy-s*.48)],fill=(60,70,86),width=max(4,int(s*.055)))
        rrs(d,[cx-s*.34,cy-s*.62,cx+s*.34,cy-s*.30],int(s*.09),fill=accent,outline=(120,84,30),width=max(3,int(s*.04)))
        d.ellipse([cx-s*.11,cy-s*.56,cx+s*.11,cy-s*.34],fill=(40,60,90))
        d.ellipse([cx-s*.045,cy-s*.50,cx+s*.045,cy-s*.41],fill=accent2)
        d.line([(cx-s*.16,cy-s*.30),(cx-s*.16,cy+s*.02)],fill=(60,70,86),width=max(3,int(s*.04)))
        d.line([(cx+s*.16,cy-s*.30),(cx+s*.16,cy+s*.02)],fill=(60,70,86),width=max(3,int(s*.04)))
        rrs(d,[cx-s*.30,cy+s*.02,cx+s*.30,cy+s*.52],int(s*.04),fill=(196,140,80),outline=(120,80,40),width=max(3,int(s*.04)))
        d.line([(cx,cy+s*.02),(cx,cy+s*.52)],fill=(150,100,55),width=max(3,int(s*.045)))
    elif kind == "dockingbay":
        # station right with port ring, ship left, guide dashes
        rrs(d,[cx+s*.55,cy-s*.95,cx+s*1.08,cy+s*.95],int(s*.06),fill=(96,110,140),outline=accent,width=max(3,int(s*.045)))
        for r in range(4):
            y=cy-s*.78+r*s*.42
            rrs(d,[cx+s*.72,y,cx+s*.94,y+s*.24],int(s*.03),fill=(255,238,170) if r%2 else (150,220,250))
        d.ellipse([cx+s*.18,cy-s*.42,cx+s*1.02,cy+s*.42],outline=accent2,width=max(6,int(s*.10)))
        d.ellipse([cx+s*.34,cy-s*.26,cx+s*.86,cy+s*.26],outline=(120,230,170),width=max(4,int(s*.06)))
        for i in range(4):
            x=cx-s*.28+i*s*.16
            d.line([(x,cy),(x+s*.09,cy)],fill=accent2,width=max(3,int(s*.045)))
        # ship
        d.polygon([(cx-s*.18,cy),(cx-s*.78,cy-s*.34),(cx-s*.66,cy),(cx-s*.78,cy+s*.34)],fill=(240,246,252),outline=accent)
        d.polygon([(cx-s*.70,cy-s*.30),(cx-s*1.02,cy-s*.62),(cx-s*.92,cy-s*.10)],fill=(220,90,80))
        d.polygon([(cx-s*.70,cy+s*.30),(cx-s*1.02,cy+s*.62),(cx-s*.92,cy+s*.10)],fill=(220,90,80))
        d.ellipse([cx-s*.62,cy-s*.15,cx-s*.34,cy+s*.15],fill=accent)
        for dx,dy,r in [(-.95,-.9,.07),(-.4,-1.0,.05),(.1,-.85,.06),(-.9,.95,.06),(0,.95,.05)]:
            d.polygon(star_pts(cx+dx*s,cy+dy*s,r*s*2),fill=(255,255,255))
    elif kind == "marsrover":
        d.polygon([(cx-s*1.12,cy+s*.72),(cx+s*1.12,cy+s*.72),(cx+s*1.12,cy+s*1.02),(cx-s*1.12,cy+s*1.02)],fill=(190,96,58))
        for dx,dy in [(-.85,.86),(-.2,.92),(.55,.84),(.95,.94)]:
            d.ellipse([cx+dx*s-s*.13,cy+dy*s-s*.06,cx+dx*s+s*.13,cy+dy*s+s*.06],fill=(150,68,40))
        # mast + camera head
        d.line([(cx-s*.42,cy-s*.28),(cx-s*.42,cy-s*.82)],fill=(210,218,230),width=max(5,int(s*.07)))
        rrs(d,[cx-s*.68,cy-s*1.04,cx-s*.16,cy-s*.78],int(s*.05),fill=(240,246,252),outline=(120,130,150),width=max(3,int(s*.04)))
        d.ellipse([cx-s*.58,cy-s*.98,cx-s*.42,cy-s*.84],fill=(40,60,90))
        d.ellipse([cx-s*.34,cy-s*.98,cx-s*.18,cy-s*.84],fill=(40,60,90))
        # body + solar panel
        rrs(d,[cx-s*.72,cy-s*.30,cx+s*.42,cy+s*.22],int(s*.07),fill=(226,232,240),outline=(120,130,150),width=max(3,int(s*.045)))
        rrs(d,[cx-s*.58,cy-s*.20,cx+s*.28,cy+s*.10],int(s*.04),fill=(52,84,140))
        for i in range(3):
            d.line([(cx-s*.58+i*s*.29,cy-s*.20),(cx-s*.58+i*s*.29,cy+s*.10)],fill=(120,180,240),width=max(2,int(s*.03)))
        # arm to rock
        d.line([(cx+s*.42,cy+s*.05),(cx+s*.72,cy+s*.34),(cx+s*.88,cy+s*.58)],fill=(210,218,230),width=max(5,int(s*.07)),joint="curve")
        d.polygon([(cx+s*.68,cy+s*.78),(cx+s*.82,cy+s*.52),(cx+s*1.02,cy+s*.60),(cx+s*1.06,cy+s*.78)],fill=(150,120,110),outline=accent)
        # legs + wheels
        for dx in (-.58,-.12,.34):
            d.line([(cx+dx*s,cy+s*.22),(cx+dx*s,cy+s*.52)],fill=(170,180,195),width=max(5,int(s*.065)))
            d.ellipse([cx+dx*s-s*.17,cy+s*.48,cx+dx*s+s*.17,cy+s*.82],fill=(58,62,72),outline=(210,218,230),width=max(3,int(s*.04)))
            d.ellipse([cx+dx*s-s*.06,cy+s*.59,cx+dx*s+s*.06,cy+s*.71],fill=(210,218,230))
    elif kind == "anttrail":
        # dotted trail nest->food around pond
        import math as _m
        for i in range(26):
            t=i/25.0
            x=cx+_m.sin(t*_m.pi*1.6)*s*.52
            y=cy+s*.62-t*s*1.30
            d.ellipse([x-s*.045,y-s*.045,x+s*.045,y+s*.045],fill=accent)
        d.ellipse([cx+s*.28,cy-s*.28,cx+s*1.02,cy+s*.34],fill=(110,200,240),outline=(70,150,200),width=max(3,int(s*.04)))
        d.arc([cx+s*.44,cy-s*.12,cx+s*.86,cy+s*.20],200,330,fill=(255,255,255),width=max(3,int(s*.04)))
        # nest mound
        d.polygon([(cx-s*.62,cy+s*.98),(cx,cy+s*.42),(cx+s*.62,cy+s*.98)],fill=(160,110,66),outline=(120,80,44))
        d.ellipse([cx-s*.17,cy+s*.66,cx+s*.17,cy+s*.94],fill=(70,46,28))
        # crumb food
        d.polygon([(cx-s*.34,cy-s*.92),(cx+s*.05,cy-s*1.10),(cx+s*.40,cy-s*.86),(cx+s*.22,cy-s*.58),(cx-s*.20,cy-s*.56)],fill=(244,196,110),outline=(190,130,60),width=max(3,int(s*.04)))
        for dx,dy in [(-.1,-.85),(.14,-.72)]:
            d.ellipse([cx+dx*s-s*.06,cy+dy*s-s*.06,cx+dx*s+s*.06,cy+dy*s+s*.06],fill=(205,150,80))
        # ants on trail
        for t in (0.22,0.45,0.68):
            x=cx+_m.sin(t*_m.pi*1.6)*s*.52; y=cy+s*.62-t*s*1.30
            for k,rr_ in enumerate((.13,.10,.08)):
                d.ellipse([x+(k-1)*s*.17-rr_*s,y-rr_*s,x+(k-1)*s*.17+rr_*s,y+rr_*s],fill=(60,38,28))
            for lx in (-.12,0,.12):
                d.line([(x+lx*s,y+s*.06),(x+lx*s-s*.08,y+s*.20)],fill=(60,38,28),width=max(2,int(s*.03)))
                d.line([(x+lx*s,y-s*.06),(x+lx*s+s*.08,y-s*.20)],fill=(60,38,28),width=max(2,int(s*.03)))
    elif kind == "beehive":
        # branch + hive
        d.line([(cx-s*1.05,cy-s*.92),(cx+s*1.05,cy-s*.92)],fill=(120,80,44),width=max(7,int(s*.11)))
        for dx in (-.8,-.45,.5,.85):
            d.ellipse([cx+dx*s-s*.20,cy-s*1.16,cx+dx*s+s*.20,cy-s*.84],fill=(90,190,100))
        d.line([(cx,cy-s*.92),(cx,cy-s*.66)],fill=(120,80,44),width=max(5,int(s*.07)))
        layers=[(-.66,.40),(-.40,.58),(-.12,.66),(.18,.58),(.46,.40)]
        for i,(dy,w) in enumerate(layers):
            rrs(d,[cx-w*s,cy+dy*s,cx+w*s,cy+(dy+.30)*s],int(s*.12),fill=(250,196,70) if i%2 else (244,176,52),outline=(190,130,40),width=max(3,int(s*.04)))
        d.ellipse([cx-s*.16,cy+s*.02,cx+s*.16,cy+s*.34],fill=(90,60,30))
        # bee
        bx,by=cx+s*.72,cy+s*.52
        d.ellipse([bx-s*.30,by-s*.62,bx+s*.02,by-s*.30],fill=(220,240,255,200),outline=(170,210,240),width=max(2,int(s*.03)))
        d.ellipse([bx-s*.34,by-s*.24,bx+s*.34,by+s*.24],fill=(255,214,70),outline=(160,120,30),width=max(3,int(s*.04)))
        for dx in (-.12,.08):
            d.rectangle([bx+dx*s,by-s*.22,bx+(dx+.13)*s,by+s*.22],fill=(60,48,36))
        d.ellipse([bx+s*.20,by-s*.10,bx+s*.34,by+s*.04],fill=(50,40,30))
        # flowers
        for dx,col in [(-.85,(255,150,190)),(-.45,(190,160,255))]:
            x=cx+dx*s; y=cy+s*.78
            d.line([(x,y),(x,cy+s*1.02)],fill=(70,160,80),width=max(4,int(s*.055)))
            for ang in range(0,360,72):
                import math as _m
                px=x+_m.cos(_m.radians(ang))*s*.15; py=y+_m.sin(_m.radians(ang))*s*.15
                d.ellipse([px-s*.12,py-s*.12,px+s*.12,py+s*.12],fill=col)
            d.ellipse([x-s*.10,y-s*.10,x+s*.10,y+s*.10],fill=(255,226,120))
    elif kind == "weatherchart":
        # sun behind cloud + rain + gauge
        for ang in range(0,360,45):
            import math as _m
            x1=cx-s*.52+_m.cos(_m.radians(ang))*s*.34; y1=cy-s*.55+_m.sin(_m.radians(ang))*s*.34
            x2=cx-s*.52+_m.cos(_m.radians(ang))*s*.48; y2=cy-s*.55+_m.sin(_m.radians(ang))*s*.48
            d.line([(x1,y1),(x2,y2)],fill=accent,width=max(4,int(s*.06)))
        d.ellipse([cx-s*.84,cy-s*.87,cx-s*.20,cy-s*.23],fill=(255,220,90),outline=(230,180,60),width=max(3,int(s*.04)))
        for dx,dy,r in [(-.15,-.28,.42),(.30,-.42,.50),(.68,-.24,.38),(0,-.05,.46),(.5,-.02,.44)]:
            d.ellipse([cx+dx*s-r*s,cy+dy*s-r*s*.72,cx+dx*s+r*s,cy+dy*s+r*s*.72],fill=(245,250,255),outline=(180,205,230),width=max(3,int(s*.04)))
        d.rectangle([cx-s*.42,cy-s*.08,cx+s*.92,cy+s*.14],fill=(245,250,255))
        for dx in (-.25,.05,.35,.65):
            d.line([(cx+dx*s,cy+s*.34),(cx+(dx-.12)*s,cy+s*.62)],fill=accent2,width=max(5,int(s*.07)))
        # pressure gauge
        gx,gy=cx-s*.55,cy+s*.62
        d.pieslice([gx-s*.42,gy-s*.42,gx+s*.42,gy+s*.42],180,360,fill=(250,250,252),outline=(120,140,170),width=max(3,int(s*.04)))
        d.arc([gx-s*.32,gy-s*.32,gx+s*.32,gy+s*.32],180,300,fill=(240,120,90),width=max(5,int(s*.07)))
        d.arc([gx-s*.32,gy-s*.32,gx+s*.32,gy+s*.32],300,360,fill=(110,210,140),width=max(5,int(s*.07)))
        d.line([(gx,gy),(gx+s*.24,gy-s*.22)],fill=(60,70,90),width=max(4,int(s*.055)))
        d.ellipse([gx-s*.07,gy-s*.07,gx+s*.07,gy+s*.07],fill=(60,70,90))
    elif kind == "zookeeper":
        # giraffe head/neck + fence + bucket
        d.polygon([(cx-s*.55,cy+s*1.02),(cx-s*.18,cy-s*.30),(cx+s*.28,cy-s*.30),(cx+s*.05,cy+s*1.02)],fill=(244,196,110),outline=(190,140,70))
        for dx,dy,r in [(-.32,.25,.13),(-.05,.55,.15),(-.28,.78,.11),(.02,.05,.10)]:
            d.ellipse([cx+dx*s-r*s,cy+dy*s-r*s,cx+dx*s+r*s,cy+dy*s+r*s],fill=(190,130,70))
        rrs(d,[cx-s*.30,cy-s*.78,cx+s*.52,cy-s*.22],int(s*.16),fill=(244,196,110),outline=(190,140,70),width=max(3,int(s*.045)))
        rrs(d,[cx+s*.22,cy-s*.66,cx+s*.66,cy-s*.30],int(s*.12),fill=(250,220,160),outline=(190,140,70),width=max(3,int(s*.04)))
        for dx in (-.12,.14):
            d.line([(cx+dx*s,cy-s*.76),(cx+dx*s,cy-s*1.0)],fill=(160,110,60),width=max(5,int(s*.07)))
            d.ellipse([cx+dx*s-s*.09,cy-s*1.10,cx+dx*s+s*.09,cy-s*.92],fill=(160,110,60))
        d.ellipse([cx-s*.42,cy-s*.72,cx-s*.14,cy-s*.50],fill=(244,196,110),outline=(190,140,70),width=max(3,int(s*.04)))
        d.ellipse([cx-s*.02,cy-s*.62,cx+s*.14,cy-s*.46],fill=(60,44,30))
        d.ellipse([cx+s*.48,cy-s*.52,cx+s*.58,cy-s*.42],fill=(120,84,50))
        d.arc([cx+s*.34,cy-s*.52,cx+s*.62,cy-s*.28],15,140,fill=(120,84,50),width=max(3,int(s*.04)))
        # leaves in mouth
        for dx,dy in [(.62,-.30),(.78,-.42),(.72,-.16)]:
            d.ellipse([cx+dx*s-s*.14,cy+dy*s-s*.08,cx+dx*s+s*.14,cy+dy*s+s*.08],fill=(90,200,110))
        # fence
        for dx in (-.95,-.55,.55,.95):
            d.rectangle([cx+dx*s-s*.05,cy+s*.55,cx+dx*s+s*.05,cy+s*1.02],fill=(150,105,60))
        d.rectangle([cx-s*1.05,cy+s*.66,cx+s*1.05,cy+s*.76],fill=(170,122,72))
        # bucket
        d.polygon([(cx+s*.42,cy+s*.72),(cx+s*.92,cy+s*.72),(cx+s*.84,cy+s*1.02),(cx+s*.50,cy+s*1.02)],fill=accent2,outline=(70,120,110))
        d.ellipse([cx+s*.50,cy+s*.60,cx+s*.84,cy+s*.76],fill=(90,200,110))

    elif kind == "aquarium":
        # tank glass + water + fish + bubbles + plant
        rrs(d,[cx-s*.95,cy-s*.72,cx+s*.95,cy+s*.82],int(s*.08),fill=(90,190,230),outline=(220,245,255),width=max(3,int(s*.05)))
        rrs(d,[cx-s*.95,cy-s*.72,cx+s*.95,cy-s*.52],int(s*.06),fill=(170,230,250))
        d.rectangle([cx-s*.95,cy+s*.60,cx+s*.95,cy+s*.82],fill=(240,214,150))
        for dx in (-.7,-.35,.05,.45,.78):
            d.ellipse([cx+dx*s-s*.09,cy+s*.62,cx+dx*s+s*.09,cy+s*.76],fill=(220,190,130))
        # plant
        for k,dx in enumerate((-.78,-.62)):
            for i in range(4):
                y=cy+s*.62-i*s*.22
                d.ellipse([cx+dx*s-s*.16+((i%2)*s*.14),y-s*.16,cx+dx*s+s*.10+((i%2)*s*.14),y+s*.08],fill=(70,200,120))
        # big fish
        d.ellipse([cx-s*.42,cy-s*.28,cx+s*.38,cy+s*.28],fill=accent,outline=(200,110,40),width=max(3,int(s*.04)))
        d.polygon([(cx+s*.30,cy),(cx+s*.72,cy-s*.34),(cx+s*.72,cy+s*.34)],fill=(240,130,60))
        for dx in (-.18,.04):
            d.arc([cx+dx*s-s*.16,cy-s*.28,cx+dx*s+s*.16,cy+s*.28],300,60,fill=(255,255,255),width=max(3,int(s*.05)))
        d.ellipse([cx-s*.34,cy-s*.16,cx-s*.20,cy-s*.02],fill=(30,40,60))
        d.ellipse([cx-s*.31,cy-s*.14,cx-s*.26,cy-s*.09],fill=(255,255,255))
        # small fish + bubbles
        d.ellipse([cx+s*.18,cy+s*.34,cx+s*.62,cy+s*.58],fill=accent2)
        d.polygon([(cx+s*.56,cy+s*.46),(cx+s*.82,cy+s*.30),(cx+s*.82,cy+s*.62)],fill=(90,210,190))
        d.ellipse([cx+s*.26,cy+s*.40,cx+s*.34,cy+s*.48],fill=(30,40,60))
        for dx,dy,r in [(-.55,-.45,.08),(-.42,-.30,.06),(.55,-.48,.07),(.68,-.32,.05)]:
            d.ellipse([cx+dx*s-r*s,cy+dy*s-r*s,cx+dx*s+r*s,cy+dy*s+r*s],outline=(255,255,255),width=max(2,int(s*.03)))
    elif kind == "bookshelf":
        # shelf frame + book rows + ladder
        rrs(d,[cx-s*.92,cy-s*.95,cx+s*.92,cy+s*.95],int(s*.05),fill=(122,80,48),outline=(84,54,30),width=max(3,int(s*.045)))
        cols=[(220,90,80),(90,160,230),(110,205,130),(250,200,90),(190,140,240),(240,150,90)]
        for row in range(3):
            y0=cy-s*.82+row*s*.60
            d.rectangle([cx-s*.82,y0,cx+s*.82,y0+s*.48],fill=(96,62,36))
            x=cx-s*.76
            i=0
            while x < cx+s*.62:
                w=s*(.13+((row*3+i)%3)*.035)
                h=s*(.36+((row+i)%2)*.08)
                rrs(d,[x,y0+s*.48-h,x+w,y0+s*.48],int(s*.02),fill=cols[(row*2+i)%6],outline=(0,0,0),width=max(1,int(s*.015)))
                d.line([(x+w*.25,y0+s*.48-h+s*.07),(x+w*.75,y0+s*.48-h+s*.07)],fill=(255,255,255),width=max(2,int(s*.025)))
                x+=w+s*.025; i+=1
            d.rectangle([cx-s*.92,y0+s*.48,cx+s*.92,y0+s*.58],fill=(150,102,60))
        # leaning book
        d.polygon([(cx+s*.58,cy+s*.42),(cx+s*.78,cy+s*.30),(cx+s*.86,cy+s*.78),(cx+s*.66,cy+s*.90)],fill=accent)
    elif kind == "museumcase":
        # glass case + pedestal + vase + gem + spotlight
        d.polygon([(cx-s*.18,cy-s*1.05),(cx+s*.18,cy-s*1.05),(cx+s*.72,cy-s*.30),(cx-s*.72,cy-s*.30)],fill=(255,240,190))
        rrs(d,[cx-s*.24,cy-s*1.12,cx+s*.24,cy-s*.96],int(s*.04),fill=(70,64,90))
        rrs(d,[cx-s*.80,cy-s*.42,cx+s*.80,cy+s*.62],int(s*.05),fill=(190,225,245),outline=(240,250,255),width=max(3,int(s*.045)))
        d.line([(cx-s*.58,cy-s*.30),(cx-s*.18,cy+s*.48)],fill=(255,255,255),width=max(4,int(s*.06)))
        # vase
        d.polygon([(cx-s*.16,cy-s*.22),(cx+s*.16,cy-s*.22),(cx+s*.30,cy+s*.08),(cx+s*.20,cy+s*.44),(cx-s*.20,cy+s*.44),(cx-s*.30,cy+s*.08)],fill=(210,120,70),outline=(150,80,44),width=max(3,int(s*.035)))
        d.rectangle([cx-s*.20,cy-s*.30,cx+s*.20,cy-s*.18],fill=(170,92,52))
        d.arc([cx-s*.22,cy+s*.02,cx+s*.22,cy+s*.34],20,160,fill=accent,width=max(4,int(s*.05)))
        # gem beside
        d.polygon([(cx+s*.42,cy+s*.18),(cx+s*.58,cy+s*.02),(cx+s*.72,cy+s*.18),(cx+s*.57,cy+s*.46)],fill=accent2,outline=(255,255,255),width=max(2,int(s*.03)))
        # pedestal
        rrs(d,[cx-s*.88,cy+s*.62,cx+s*.88,cy+s*.82],int(s*.04),fill=(86,74,110),outline=accent,width=max(3,int(s*.04)))
        d.rectangle([cx-s*.60,cy+s*.82,cx+s*.60,cy+s*1.0],fill=(64,54,88))
        rrs(d,[cx-s*.22,cy+s*.66,cx+s*.22,cy+s*.78],int(s*.03),fill=accent)
    elif kind == "bouquet":
        # wrap cone + flowers + ribbon
        d.polygon([(cx-s*.62,cy-s*.05),(cx+s*.62,cy-s*.05),(cx+s*.16,cy+s*1.02),(cx-s*.16,cy+s*1.02)],fill=(250,240,220),outline=(210,180,150),width=max(3,int(s*.04)))
        d.polygon([(cx-s*.62,cy-s*.05),(cx,cy+s*.45),(cx-s*.16,cy+s*1.02)],fill=(240,224,196))
        for dx in (-.34,-.12,.12,.34):
            d.line([(cx+dx*s,cy-s*.02),(cx,cy+s*.72)],fill=(80,170,100),width=max(4,int(s*.05)))
        flowers=[(-.58,-.34,(255,150,190)),(-.20,-.62,(255,110,160)),(.22,-.62,(255,220,110)),(.58,-.34,(200,160,255)),(0,-.28,(255,255,255)),(-.38,-.78,(255,190,210)),(.40,-.80,(255,160,120))]
        for dx,dy,col in flowers:
            x,y=cx+dx*s,cy+dy*s
            for ang in range(0,360,60):
                px=x+_m.cos(_m.radians(ang))*s*.16; py=y+_m.sin(_m.radians(ang))*s*.16
                d.ellipse([px-s*.14,py-s*.14,px+s*.14,py+s*.14],fill=col)
            d.ellipse([x-s*.10,y-s*.10,x+s*.10,y+s*.10],fill=(255,214,80))
        for dx,dy in [(-.82,-.55),(.82,-.58),(-.72,-.10),(.74,-.08)]:
            d.ellipse([cx+dx*s-s*.16,cy+dy*s-s*.09,cx+dx*s+s*.16,cy+dy*s+s*.09],fill=(90,200,120))
        # ribbon bow
        d.polygon([(cx,cy+s*.66),(cx-s*.42,cy+s*.48),(cx-s*.40,cy+s*.84)],fill=(235,90,130))
        d.polygon([(cx,cy+s*.66),(cx+s*.42,cy+s*.48),(cx+s*.40,cy+s*.84)],fill=(235,90,130))
        d.ellipse([cx-s*.11,cy+s*.55,cx+s*.11,cy+s*.77],fill=(210,60,110))
    elif kind == "potionmix":
        # cauldron + brew + bubbles + flasks
        for dx,dy,r in [(-.30,-.78,.13),(0,-.95,.17),(.34,-.76,.11),(.14,-.62,.09)]:
            d.ellipse([cx+dx*s-r*s,cy+dy*s-r*s,cx+dx*s+r*s,cy+dy*s+r*s],fill=(170,255,205),outline=(110,220,160),width=max(2,int(s*.03)))
        d.ellipse([cx-s*.78,cy-s*.48,cx+s*.78,cy-s*.10],fill=accent,outline=(90,200,140),width=max(3,int(s*.04)))
        for dx,dy,r in [(-.45,-.32,.10),(-.05,-.38,.13),(.38,-.30,.09)]:
            d.ellipse([cx+dx*s-r*s,cy+dy*s-r*s*.7,cx+dx*s+r*s,cy+dy*s+r*s*.7],fill=(210,255,230))
        d.pieslice([cx-s*.82,cy-s*.62,cx+s*.82,cy+s*.95],0,180,fill=(56,50,76),outline=(30,26,46),width=max(3,int(s*.045)))
        d.rectangle([cx-s*.82,cy-s*.30,cx+s*.82,cy-s*.16],fill=(56,50,76))
        d.arc([cx-s*.55,cy+s*.05,cx+s*.55,cy+s*.72],15,165,fill=(120,110,150),width=max(5,int(s*.06)))
        # spoon
        d.line([(cx+s*.30,cy-s*.42),(cx+s*.78,cy-s*1.02)],fill=(170,120,70),width=max(6,int(s*.08)))
        d.ellipse([cx+s*.16,cy-s*.56,cx+s*.44,cy-s*.30],fill=(200,150,90))
        # legs + fire
        for dx in (-.52,.52):
            d.polygon([(cx+dx*s-s*.10,cy+s*.72),(cx+dx*s+s*.10,cy+s*.72),(cx+dx*s+s*.16,cy+s*.98),(cx+dx*s-s*.16,cy+s*.98)],fill=(40,36,58))
        for dx,h,col in [(-.34,.34,(255,140,60)),(0,.46,(255,190,80)),(.34,.34,(255,140,60))]:
            d.polygon([(cx+dx*s-s*.16,cy+s*1.02),(cx+dx*s,cy+s*(1.02-h)),(cx+dx*s+s*.16,cy+s*1.02)],fill=col)
        # flask
        fx=cx-s*.88
        d.polygon([(fx-s*.07,cy+s*.18),(fx+s*.07,cy+s*.18),(fx+s*.20,cy+s*.62),(fx-s*.20,cy+s*.62)],fill=accent2,outline=(255,255,255),width=max(2,int(s*.03)))
        d.rectangle([fx-s*.08,cy+s*.02,fx+s*.08,cy+s*.20],fill=(220,240,250))
    elif kind == "anvil":
        # anvil + hammer + hot metal + sparks
        d.polygon([(cx-s*1.0,cy-s*.28),(cx-s*.30,cy-s*.42),(cx+s*.72,cy-s*.42),(cx+s*.72,cy-s*.10),(cx+s*.28,cy+s*.02),(cx+s*.28,cy+s*.34),(cx+s*.62,cy+s*.34),(cx+s*.62,cy+s*.62),(cx-s*.62,cy+s*.62),(cx-s*.62,cy+s*.34),(cx-s*.28,cy+s*.34),(cx-s*.28,cy+s*.02),(cx-s*.62,cy-s*.10)],fill=(92,100,118),outline=(52,58,72),width=max(3,int(s*.045)))
        d.rectangle([cx-s*.30,cy-s*.42,cx+s*.72,cy-s*.30],fill=(150,160,180))
        # glowing workpiece
        rrs(d,[cx-s*.34,cy-s*.62,cx+s*.44,cy-s*.42],int(s*.06),fill=(255,150,50),outline=(255,210,110),width=max(3,int(s*.04)))
        # hammer
        d.line([(cx+s*.18,cy-s*.58),(cx+s*.78,cy-s*1.05)],fill=(170,120,70),width=max(7,int(s*.10)))
        rrs(d,[cx-s*.02,cy-s*1.12,cx+s*.52,cy-s*.78],int(s*.05),fill=(110,118,136),outline=(60,66,82),width=max(3,int(s*.04)))
        # stump
        d.rectangle([cx-s*.72,cy+s*.62,cx+s*.72,cy+s*1.0],fill=(140,96,58),outline=(100,66,38),width=max(3,int(s*.04)))
        for dx in (-.45,-.15,.18,.48):
            d.line([(cx+dx*s,cy+s*.66),(cx+dx*s,cy+s*.98)],fill=(110,74,44),width=max(3,int(s*.04)))
        # sparks
        for ang in (200,235,270,305,340):
            x1=cx+s*.05+_m.cos(_m.radians(ang))*s*.30; y1=cy-s*.52+_m.sin(_m.radians(ang))*s*.30
            x2=cx+s*.05+_m.cos(_m.radians(ang))*s*.48; y2=cy-s*.52+_m.sin(_m.radians(ang))*s*.48
            d.line([(x1,y1),(x2,y2)],fill=accent2,width=max(4,int(s*.055)))
            d.ellipse([x2-s*.045,y2-s*.045,x2+s*.045,y2+s*.045],fill=(255,226,140))
    elif kind == "tailor":
        # dress form + tape + scissors
        d.line([(cx,cy+s*.42),(cx,cy+s*.86)],fill=(120,90,60),width=max(6,int(s*.08)))
        d.line([(cx-s*.42,cy+s*1.0),(cx+s*.42,cy+s*1.0)],fill=(120,90,60),width=max(7,int(s*.09)))
        d.line([(cx,cy+s*.86),(cx-s*.36,cy+s*1.0)],fill=(120,90,60),width=max(5,int(s*.06)))
        d.line([(cx,cy+s*.86),(cx+s*.36,cy+s*1.0)],fill=(120,90,60),width=max(5,int(s*.06)))
        # dress
        d.polygon([(cx-s*.20,cy-s*.86),(cx+s*.20,cy-s*.86),(cx+s*.30,cy-s*.30),(cx+s*.62,cy+s*.48),(cx-s*.62,cy+s*.48),(cx-s*.30,cy-s*.30)],fill=(200,110,190),outline=(150,70,145),width=max(3,int(s*.04)))
        d.polygon([(cx-s*.30,cy-s*.30),(cx+s*.30,cy-s*.30),(cx+s*.62,cy+s*.48),(cx-s*.62,cy+s*.48)],fill=(220,140,210))
        for dx,dy in [(-.3,.15),(0,.28),(.3,.12),(-.15,-.05),(.18,-.08)]:
            d.polygon(star_pts(cx+dx*s,cy+dy*s,s*.09),fill=(255,240,250))
        d.ellipse([cx-s*.13,cy-s*1.02,cx+s*.13,cy-s*.80],fill=(240,220,200),outline=(180,150,120),width=max(3,int(s*.035)))
        # measuring tape around waist
        d.arc([cx-s*.48,cy-s*.48,cx+s*.48,cy+s*.02],0,180,fill=(255,226,120),width=max(9,int(s*.13)))
        for i in range(7):
            ang=_m.radians(15+i*25)
            x=cx+_m.cos(ang)*s*.48; y=cy-s*.23+_m.sin(ang)*s*.25
            d.line([(x,y-s*.05),(x,y+s*.05)],fill=(120,90,30),width=max(2,int(s*.03)))
        d.rectangle([cx+s*.40,cy-s*.28,cx+s*.56,cy+s*.34],fill=(255,226,120),outline=(200,170,80),width=max(2,int(s*.03)))
        # scissors
        sx,sy=cx-s*.78,cy+s*.62
        d.line([(sx,sy),(sx+s*.34,sy-s*.30)],fill=(200,208,220),width=max(5,int(s*.06)))
        d.line([(sx,sy-s*.30),(sx+s*.34,sy)],fill=(200,208,220),width=max(5,int(s*.06)))
        d.ellipse([sx-s*.14,sy-s*.02,sx+s*.06,sy+s*.18],outline=accent,width=max(4,int(s*.05)))
        d.ellipse([sx-s*.14,sy-s*.48,sx+s*.06,sy-s*.28],outline=accent,width=max(4,int(s*.05)))
    elif kind == "farmfield":
        # sun + field rows + barn + crops
        for ang in range(0,360,45):
            x1=cx+s*.62+_m.cos(_m.radians(ang))*s*.30; y1=cy-s*.68+_m.sin(_m.radians(ang))*s*.30
            x2=cx+s*.62+_m.cos(_m.radians(ang))*s*.43; y2=cy-s*.68+_m.sin(_m.radians(ang))*s*.43
            d.line([(x1,y1),(x2,y2)],fill=accent,width=max(4,int(s*.055)))
        d.ellipse([cx+s*.36,cy-s*.94,cx+s*.88,cy-s*.42],fill=(255,220,90),outline=(230,180,60),width=max(3,int(s*.04)))
        # barn
        rrs(d,[cx-s*.95,cy-s*.42,cx-s*.28,cy+s*.18],int(s*.04),fill=(205,80,70),outline=(150,50,44),width=max(3,int(s*.04)))
        d.polygon([(cx-s*1.02,cy-s*.42),(cx-s*.62,cy-s*.78),(cx-s*.20,cy-s*.42)],fill=(140,90,60),outline=(100,62,40))
        rrs(d,[cx-s*.78,cy-s*.16,cx-s*.46,cy+s*.18],int(s*.03),fill=(250,240,220),outline=(150,50,44),width=max(3,int(s*.035)))
        d.line([(cx-s*.78,cy-s*.16),(cx-s*.46,cy+s*.18)],fill=(150,50,44),width=max(3,int(s*.04)))
        d.line([(cx-s*.46,cy-s*.16),(cx-s*.78,cy+s*.18)],fill=(150,50,44),width=max(3,int(s*.04)))
        # field
        d.polygon([(cx-s*1.05,cy+s*1.02),(cx-s*.55,cy+s*.18),(cx+s*1.05,cy+s*.18),(cx+s*1.05,cy+s*1.02)],fill=(150,105,62))
        for i in range(5):
            x_top=cx-s*.40+i*s*.34; x_bot=cx-s*.95+i*s*.48
            d.line([(x_top,cy+s*.20),(x_bot,cy+s*1.0)],fill=(110,76,42),width=max(5,int(s*.07)))
        for row in range(3):
            y=cy+s*(.38+row*.24)
            for i in range(5):
                x=cx-s*.62+i*s*.36+row*s*.05
                d.line([(x,y+s*.10),(x,y-s*.10)],fill=(90,200,100),width=max(4,int(s*.05)))
                d.ellipse([x-s*.10,y-s*.20,x+s*.10,y-s*.02],fill=(120,220,120))
        # cloud
        for dx,dy,r in [(-.55,-.82,.26),(-.28,-.90,.32),(-.02,-.80,.24)]:
            d.ellipse([cx+dx*s-r*s,cy+dy*s-r*s*.7,cx+dx*s+r*s,cy+dy*s+r*s*.7],fill=(250,252,255))
    elif kind == "vineyard":
        # vine rows + posts + grapes + sprinkler spray
        d.polygon([(cx-s*1.05,cy+s*1.02),(cx-s*.70,cy-s*.10),(cx+s*1.05,cy-s*.10),(cx+s*1.05,cy+s*1.02)],fill=(120,86,54))
        for row in range(3):
            y=cy+s*(-.02+row*.34)
            d.line([(cx-s*.95,y+s*.22),(cx+s*.95,y+s*.22)],fill=(100,70,44),width=max(4,int(s*.05)))
            for i in range(4):
                x=cx-s*.72+i*s*.48
                d.rectangle([x-s*.035,y-s*.16,x+s*.035,y+s*.30],fill=(140,100,62))
                for dx,dy in [(-.14,-.14),(0,-.24),(.14,-.14),(-.07,-.02),(.08,-.02)]:
                    d.ellipse([x+dx*s-s*.13,y+dy*s-s*.10,x+dx*s+s*.13,y+dy*s+s*.10],fill=(80,185,95))
                # grape cluster
                for gx,gy in [(0,.10),(-.07,.20),(.07,.20),(0,.30)]:
                    d.ellipse([x+gx*s-s*.065,y+gy*s-s*.065,x+gx*s+s*.065,y+gy*s+s*.065],fill=(150,90,200))
        # sprinkler
        sx,sy=cx,cy-s*.62
        d.line([(sx,sy+s*.42),(sx,sy)],fill=(90,100,115),width=max(6,int(s*.08)))
        d.polygon([(sx-s*.14,sy+s*.02),(sx+s*.14,sy+s*.02),(sx,sy-s*.16)],fill=accent)
        for ang in (205,235,270,305,335):
            for t in (.35,.6,.85):
                x=sx+_m.cos(_m.radians(ang))*s*.78*t; y=sy+_m.sin(_m.radians(ang))*s*.55*t+s*.30*t*t
                d.ellipse([x-s*.04,y-s*.04,x+s*.04,y+s*.04],fill=accent)
        d.ellipse([sx-s*.10,sy+s*.38,sx+s*.10,sy+s*.50],fill=(90,100,115))
    elif kind == "chicken":
        # hen + eggs + nest + fox ears peeking
        # fox behind fence
        d.polygon([(cx+s*.52,cy-s*.92),(cx+s*.66,cy-s*.58),(cx+s*.42,cy-s*.58)],fill=(240,130,60))
        d.polygon([(cx+s*.88,cy-s*.92),(cx+s*.98,cy-s*.58),(cx+s*.74,cy-s*.58)],fill=(240,130,60))
        d.ellipse([cx+s*.40,cy-s*.72,cx+s*1.0,cy-s*.22],fill=(245,150,75),outline=(200,105,45),width=max(3,int(s*.035)))
        d.polygon([(cx+s*.56,cy-s*.38),(cx+s*.84,cy-s*.38),(cx+s*.70,cy-s*.16)],fill=(255,240,225))
        d.ellipse([cx+s*.66,cy-s*.34,cx+s*.74,cy-s*.26],fill=(50,36,30))
        for dx in (.52,.88):
            d.ellipse([cx+dx*s-s*.045,cy-s*.56,cx+dx*s+s*.045,cy-s*.47],fill=(50,36,30))
        # fence
        for dx in (-.95,-.55,-.15,.25,.65,.98):
            d.rectangle([cx+dx*s-s*.05,cy-s*.28,cx+dx*s+s*.05,cy+s*.30],fill=(170,122,72))
        d.rectangle([cx-s*1.05,cy-s*.16,cx+s*1.05,cy-s*.05],fill=(190,140,86))
        d.rectangle([cx-s*1.05,cy+s*.12,cx+s*1.05,cy+s*.23],fill=(190,140,86))
        # hen body
        d.ellipse([cx-s*.78,cy-s*.10,cx+s*.18,cy+s*.72],fill=(252,250,246),outline=(205,195,180),width=max(3,int(s*.04)))
        d.ellipse([cx-s*.58,cy+s*.08,cx-s*.02,cy+s*.58],fill=(240,234,222))
        d.arc([cx-s*.52,cy+s*.12,cx-s*.08,cy+s*.54],300,80,fill=(205,195,180),width=max(4,int(s*.05)))
        # tail
        for ang in (-50,-25,0):
            d.polygon([(cx-s*.66,cy+s*.08),(cx-s*1.02,cy+s*.08+_m.sin(_m.radians(ang))*s*.5),(cx-s*.60,cy+s*.34)],fill=(240,234,222),outline=(205,195,180))
        # head
        d.ellipse([cx-s*.08,cy-s*.62,cx+s*.42,cy-s*.12],fill=(252,250,246),outline=(205,195,180),width=max(3,int(s*.04)))
        for dx in (-.02,.12,.26):
            d.ellipse([cx+dx*s-s*.09,cy-s*.82,cx+dx*s+s*.09,cy-s*.58],fill=(230,70,70))
        d.polygon([(cx+s*.38,cy-s*.42),(cx+s*.66,cy-s*.32),(cx+s*.38,cy-s*.20)],fill=(250,180,60))
        d.ellipse([cx+s*.14,cy-s*.46,cx+s*.24,cy-s*.36],fill=(50,40,34))
        d.ellipse([cx+s*.18,cy-s*.20,cx+s*.34,cy+s*.02],fill=(230,70,70))
        # legs
        for dx in (-.42,-.14):
            d.line([(cx+dx*s,cy+s*.70),(cx+dx*s,cy+s*.92)],fill=(250,180,60),width=max(5,int(s*.06)))
            d.line([(cx+dx*s-s*.10,cy+s*.94),(cx+dx*s+s*.12,cy+s*.94)],fill=(250,180,60),width=max(4,int(s*.05)))
        # nest + eggs
        d.pieslice([cx+s*.28,cy+s*.52,cx+s*1.02,cy+s*1.06],0,180,fill=(190,145,80),outline=(150,110,56),width=max(3,int(s*.04)))
        for dx,dy in [(.48,.62),(.68,.56),(.84,.64)]:
            d.ellipse([cx+dx*s-s*.11,cy+dy*s-s*.14,cx+dx*s+s*.11,cy+dy*s+s*.10],fill=(255,246,230),outline=(220,200,170),width=max(2,int(s*.03)))
        for i in range(4):
            d.arc([cx+s*.34,cy+s*(.66+i*.09),cx+s*.96,cy+s*(.86+i*.09)],10,170,fill=(160,118,62),width=max(3,int(s*.04)))

    elif kind == "sheepdog":
        # meadow, fence pen, sheep, dog
        d.ellipse([cx-s*1.05,cy+s*.55,cx+s*1.05,cy+s*1.0],fill=(90,170,80))
        for dx in (.55,.78,1.0):
            d.rectangle([cx+dx*s-s*.045,cy-s*.15,cx+dx*s+s*.045,cy+s*.62],fill=(170,122,72))
        d.rectangle([cx+s*.48,cy+s*.02,cx+s*1.05,cy+s*.13],fill=(190,140,86))
        d.rectangle([cx+s*.48,cy+s*.36,cx+s*1.05,cy+s*.47],fill=(190,140,86))
        # sheep in pen
        for ox,oy in [(.68,.30),(.88,.44)]:
            for a in range(7):
                ang=a*0.9
                d.ellipse([cx+ox*s+_m.cos(ang)*s*.13-s*.13,cy+oy*s+_m.sin(ang)*s*.09-s*.13,cx+ox*s+_m.cos(ang)*s*.13+s*.13,cy+oy*s+_m.sin(ang)*s*.09+s*.13],fill=(252,250,244))
            d.ellipse([cx+ox*s+s*.10,cy+oy*s-s*.10,cx+ox*s+s*.30,cy+oy*s+s*.10],fill=(70,60,58))
            d.ellipse([cx+ox*s+s*.20,cy+oy*s-s*.05,cx+ox*s+s*.26,cy+oy*s+s*.01],fill=(255,255,255))
        # stray sheep left
        for a in range(7):
            ang=a*0.9
            d.ellipse([cx-s*.72+_m.cos(ang)*s*.12-s*.12,cy+s*.18+_m.sin(ang)*s*.08-s*.12,cx-s*.72+_m.cos(ang)*s*.12+s*.12,cy+s*.18+_m.sin(ang)*s*.08+s*.12],fill=(252,250,244))
        d.ellipse([cx-s*.58,cy+s*.08,cx-s*.40,cy+s*.28],fill=(70,60,58))
        d.ellipse([cx-s*.50,cy+s*.14,cx-s*.44,cy+s*.20],fill=(255,255,255))
        # dog center
        d.polygon([(cx-s*.28,cy+s*.30),(cx-s*.58,cy+s*.02),(cx-s*.20,cy+s*.52)],fill=(60,52,58))
        d.ellipse([cx-s*.34,cy+s*.18,cx+s*.30,cy+s*.66],fill=(70,60,68))
        d.ellipse([cx-s*.10,cy+s*.34,cx+s*.30,cy+s*.66],fill=(252,250,244))
        for dx in (-.20,.14):
            d.rectangle([cx+dx*s,cy+s*.60,cx+dx*s+s*.10,cy+s*.86],fill=(60,52,58))
        d.ellipse([cx+s*.12,cy-s*.28,cx+s*.62,cy+s*.24],fill=(70,60,68))
        d.polygon([(cx+s*.18,cy-s*.20),(cx+s*.24,cy-s*.52),(cx+s*.40,cy-s*.24)],fill=(50,42,50))
        d.ellipse([cx+s*.30,cy-s*.26,cx+s*.52,cy+s*.18],fill=(252,250,244))
        d.polygon([(cx+s*.48,cy-s*.02),(cx+s*.74,cy+s*.08),(cx+s*.48,cy+s*.20)],fill=(252,250,244))
        d.ellipse([cx+s*.66,cy+s*.02,cx+s*.76,cy+s*.13],fill=(30,26,30))
        d.ellipse([cx+s*.34,cy-s*.12,cx+s*.44,cy-s*.02],fill=(30,26,30))
        d.arc([cx+s*.38,cy+s*.02,cx+s*.62,cy+s*.24],10,110,fill=(200,90,90),width=max(3,int(s*.045)))
        # sun + cloud
        d.ellipse([cx-s*1.02,cy-s*1.02,cx-s*.62,cy-s*.62],fill=(255,226,130))
        for ox,oy,r in [(.55,-.82,.20),(.78,-.88,.24),(1.0,-.80,.17)]:
            d.ellipse([cx+ox*s-r*s,cy+oy*s-r*s*.62,cx+ox*s+r*s,cy+oy*s+r*s*.62],fill=(255,255,255))
    elif kind == "horse":
        # stable arch + horse head
        rrs(d,[cx-s*.95,cy-s*.95,cx+s*.95,cy+s*.95],s*.16,fill=(150,104,66))
        rrs(d,[cx-s*.78,cy-s*.78,cx+s*.78,cy+s*.78],s*.12,fill=(196,150,96))
        for dx in (-.5,-.17,.17,.5):
            d.line([(cx+dx*s,cy-s*.78),(cx+dx*s,cy+s*.78)],fill=(170,122,72),width=max(3,int(s*.04)))
        # neck + head
        d.polygon([(cx-s*.55,cy+s*.85),(cx-s*.30,cy-s*.45),(cx+s*.25,cy-s*.62),(cx+s*.30,cy+s*.85)],fill=(150,96,58))
        d.polygon([(cx-s*.32,cy-s*.42),(cx+s*.28,cy-s*.66),(cx+s*.78,cy-s*.08),(cx+s*.62,cy+s*.34),(cx+s*.05,cy+s*.30),(cx-s*.22,cy-s*.05)],fill=(166,108,66))
        d.polygon([(cx+s*.55,cy+s*.05),(cx+s*.82,cy+s*.02),(cx+s*.68,cy+s*.38),(cx+s*.42,cy+s*.34)],fill=(232,196,158))
        d.ellipse([cx+s*.62,cy+s*.14,cx+s*.72,cy+s*.26],fill=(90,58,40))
        # mane
        for i in range(6):
            yy=cy-s*.62+i*s*.24
            d.polygon([(cx-s*.30,yy),(cx-s*.62,yy+s*.16),(cx-s*.24,yy+s*.28)],fill=(84,52,34))
        d.polygon([(cx-s*.18,cy-s*.58),(cx-s*.10,cy-s*.95),(cx+s*.10,cy-s*.64)],fill=(150,96,58))
        d.polygon([(cx-s*.10,cy-s*.62),(cx-s*.05,cy-s*.86),(cx+s*.05,cy-s*.64)],fill=(232,170,150))
        # eye + blaze + bridle
        d.ellipse([cx+s*.08,cy-s*.34,cx+s*.24,cy-s*.18],fill=(40,28,22))
        d.ellipse([cx+s*.13,cy-s*.31,cx+s*.19,cy-s*.25],fill=(255,255,255))
        d.polygon([(cx+s*.22,cy-s*.60),(cx+s*.40,cy-s*.52),(cx+s*.58,cy+s*.10),(cx+s*.44,cy+s*.16)],fill=(252,248,240))
        d.line([(cx-s*.05,cy+s*.28),(cx+s*.62,cy+s*.30)],fill=(190,60,60),width=max(4,int(s*.07)))
        d.ellipse([cx+s*.02,cy+s*.20,cx+s*.16,cy+s*.34],outline=(255,210,90),width=max(3,int(s*.045)))
        # hearts + hay
        for ox,oy,sc in [(-.72,-.72,.16),(.72,-.78,.13)]:
            d.polygon([(cx+ox*s,cy+oy*s+sc*s),(cx+(ox-sc)*s,cy+oy*s-sc*.3*s),(cx+(ox-sc*.45)*s,cy+(oy-sc)*s),(cx+ox*s,cy+(oy-sc*.45)*s),(cx+(ox+sc*.45)*s,cy+(oy-sc)*s),(cx+(ox+sc)*s,cy+oy*s-sc*.3*s)],fill=(240,110,140))
        for i in range(5):
            d.line([(cx-s*.85+i*s*.12,cy+s*.92),(cx-s*.70+i*s*.12,cy+s*.70)],fill=(240,210,110),width=max(3,int(s*.045)))
    elif kind == "catcafe":
        # cafe window, table, cat, cup
        rrs(d,[cx-s*.95,cy-s*.95,cx+s*.95,cy+s*.55],s*.14,fill=(250,232,210),outline=(170,120,90),width=max(4,int(s*.05)))
        d.line([(cx,cy-s*.95),(cx,cy+s*.55)],fill=(170,120,90),width=max(4,int(s*.05)))
        d.line([(cx-s*.95,cy-s*.20),(cx+s*.95,cy-s*.20)],fill=(170,120,90),width=max(4,int(s*.05)))
        for i in range(5):
            d.polygon([(cx-s*.95+i*s*.38,cy-s*.95),(cx-s*.76+i*s*.38,cy-s*.95),(cx-s*.86+i*s*.38,cy-s*.68)],fill=(230,120,130) if i%2==0 else (252,248,240))
        # cat body sitting
        d.ellipse([cx-s*.52,cy+s*.05,cx+s*.18,cy+s*.78],fill=(245,160,90))
        d.ellipse([cx-s*.36,cy+s*.30,cx+s*.02,cy+s*.78],fill=(255,240,224))
        d.polygon([(cx+s*.10,cy+s*.62),(cx+s*.72,cy+s*.40),(cx+s*.78,cy+s*.66),(cx+s*.18,cy+s*.80)],fill=(245,160,90))
        for i in range(3):
            d.line([(cx+s*(.38+i*.13),cy+s*(.52-i*.03)),(cx+s*(.44+i*.13),cy+s*(.68-i*.03))],fill=(210,120,60),width=max(3,int(s*.04)))
        # head
        d.polygon([(cx-s*.52,cy-s*.28),(cx-s*.56,cy-s*.66),(cx-s*.22,cy-s*.44)],fill=(245,160,90))
        d.polygon([(cx+s*.02,cy-s*.44),(cx+s*.20,cy-s*.66),(cx+s*.16,cy-s*.24)],fill=(245,160,90))
        d.polygon([(cx-s*.47,cy-s*.36),(cx-s*.49,cy-s*.56),(cx-s*.30,cy-s*.42)],fill=(255,190,190))
        d.polygon([(cx+s*.05,cy-s*.42),(cx+s*.15,cy-s*.56),(cx+s*.12,cy-s*.32)],fill=(255,190,190))
        d.ellipse([cx-s*.58,cy-s*.48,cx+s*.24,cy+s*.22],fill=(250,176,104))
        for dx in (-.34,-.17,0):
            d.line([(cx+dx*s,cy-s*.46),(cx+dx*s,cy-s*.32)],fill=(210,120,60),width=max(3,int(s*.04)))
        for dx in (-.36,-.02):
            d.arc([cx+dx*s,cy-s*.20,cx+(dx+.20)*s,cy-s*.02],15,165,fill=(70,50,40),width=max(3,int(s*.045)))
        d.polygon([(cx-s*.23,cy-s*.04),(cx-s*.11,cy-s*.04),(cx-s*.17,cy+s*.05)],fill=(240,120,140))
        d.arc([cx-s*.30,cy-s*.02,cx-s*.17,cy+s*.12],0,140,fill=(70,50,40),width=max(3,int(s*.04)))
        d.arc([cx-s*.17,cy-s*.02,cx-s*.04,cy+s*.12],40,180,fill=(70,50,40),width=max(3,int(s*.04)))
        for dy in (-.02,.06):
            d.line([(cx-s*.58,cy+dy*s),(cx-s*.36,cy+(dy+.03)*s)],fill=(160,130,110),width=max(2,int(s*.03)))
            d.line([(cx+s*.02,cy+(dy+.03)*s),(cx+s*.24,cy+dy*s)],fill=(160,130,110),width=max(2,int(s*.03)))
        # table + cup with steam heart
        d.rectangle([cx+s*.34,cy+s*.52,cx+s*1.0,cy+s*.64],fill=(150,104,66))
        d.rectangle([cx+s*.62,cy+s*.64,cx+s*.72,cy+s*.95],fill=(130,90,56))
        rrs(d,[cx+s*.46,cy+s*.28,cx+s*.84,cy+s*.54],s*.08,fill=(255,255,255),outline=(190,160,150),width=max(3,int(s*.04)))
        d.arc([cx+s*.80,cy+s*.32,cx+s*1.0,cy+s*.52],270,90,fill=(190,160,150),width=max(4,int(s*.05)))
        d.ellipse([cx+s*.50,cy+s*.30,cx+s*.80,cy+s*.40],fill=(150,96,58))
        d.polygon([(cx+s*.65,cy+s*.16),(cx+s*.55,cy+s*.02),(cx+s*.60,cy-s*.08),(cx+s*.65,cy+s*.0),(cx+s*.70,cy-s*.08),(cx+s*.75,cy+s*.02)],fill=(240,120,150))
    elif kind == "pastrycase":
        # glass display case with pastries
        rrs(d,[cx-s*1.0,cy-s*.72,cx+s*1.0,cy+s*.82],s*.12,fill=(220,240,250),outline=(150,110,90),width=max(5,int(s*.06)))
        d.rectangle([cx-s*1.0,cy+s*.62,cx+s*1.0,cy+s*.82],fill=(170,120,90))
        for yy in (-.05,.38):
            d.rectangle([cx-s*.92,cy+yy*s,cx+s*.92,cy+(yy+.07)*s],fill=(190,150,110))
        # top row: croissant, tart, eclair
        d.arc([cx-s*.88,cy-s*.58,cx-s*.30,cy-s*.02],200,340,fill=(232,170,90),width=max(6,int(s*.16)))
        for i in range(3):
            d.line([(cx-s*(.74-i*.16),cy-s*.48),(cx-s*(.70-i*.16),cy-s*.22)],fill=(196,130,60),width=max(3,int(s*.04)))
        d.ellipse([cx-s*.20,cy-s*.42,cx+s*.28,cy-s*.04],fill=(240,200,120),outline=(200,150,80),width=max(3,int(s*.04)))
        for ox,oy in [(-.08,-.30),(.08,-.34),(.0,-.18),(.14,-.20)]:
            d.ellipse([cx+ox*s-s*.07,cy+oy*s-s*.07,cx+ox*s+s*.07,cy+oy*s+s*.07],fill=(220,70,90))
        rrs(d,[cx+s*.40,cy-s*.44,cx+s*.90,cy-s*.12],s*.15,fill=(120,76,48))
        rrs(d,[cx+s*.44,cy-s*.40,cx+s*.86,cy-s*.24],s*.08,fill=(160,104,66))
        # bottom row: cupcake, donut, slice
        d.polygon([(cx-s*.84,cy+s*.16),(cx-s*.36,cy+s*.16),(cx-s*.46,cy+s*.56),(cx-s*.74,cy+s*.56)],fill=(220,130,160))
        for ox,oy,r in [(-.72,.12,.16),(-.48,.12,.16),(-.60,-.02,.18)]:
            d.ellipse([cx+ox*s-r*s,cy+oy*s-r*s,cx+ox*s+r*s,cy+oy*s+r*s],fill=(255,220,235))
        d.ellipse([cx-s*.66,cy-s*.26,cx-s*.54,cy-s*.14],fill=(220,60,80))
        d.ellipse([cx-s*.16,cy+s*.02,cx+s*.34,cy+s*.52],fill=(240,190,120))
        d.ellipse([cx-s*.10,cy+s*.08,cx+s*.28,cy+s*.40],fill=(255,150,190))
        d.ellipse([cx+s*.02,cy+s*.18,cx+s*.16,cy+s*.32],fill=(220,240,250))
        for ox,oy in [(-.02,.16),(.18,.14),(.06,.34)]:
            d.line([(cx+ox*s,cy+oy*s),(cx+(ox+.07)*s,cy+(oy+.04)*s)],fill=(255,255,255),width=max(3,int(s*.04)))
        d.polygon([(cx+s*.48,cy+s*.52),(cx+s*.92,cy+s*.52),(cx+s*.92,cy+s*.14)],fill=(255,240,210),outline=(220,180,120))
        d.polygon([(cx+s*.60,cy+s*.52),(cx+s*.92,cy+s*.52),(cx+s*.92,cy+s*.28)],fill=(255,170,200))
        d.ellipse([cx+s*.80,cy+s*.06,cx+s*.94,cy+s*.20],fill=(220,60,80))
        # price tags + glass shine
        for dx in (-.60,0,.62):
            rrs(d,[cx+dx*s-s*.14,cy+s*.66,cx+dx*s+s*.14,cy+s*.80],s*.04,fill=(255,255,255))
            d.line([(cx+dx*s-s*.08,cy+s*.73),(cx+dx*s+s*.08,cy+s*.73)],fill=(120,90,70),width=max(3,int(s*.04)))
        d.polygon([(cx-s*.80,cy-s*.66),(cx-s*.48,cy-s*.66),(cx-s*.84,cy+s*.30),(cx-s*1.0,cy+s*.30)],fill=(255,255,255))
    elif kind == "icecream":
        # cone with 3 scoops + cherry
        d.polygon([(cx-s*.52,cy+s*.18),(cx+s*.52,cy+s*.18),(cx,cy+s*1.0)],fill=(232,180,110),outline=(196,140,74),width=max(3,int(s*.04)))
        for i in range(-2,3):
            d.line([(cx+i*s*.20,cy+s*.22),(cx+i*s*.07,cy+s*.86)],fill=(196,140,74),width=max(3,int(s*.04)))
            d.line([(cx-s*.44,cy+s*(.36+abs(i)*.02)),(cx+s*.44,cy+s*(.36+abs(i)*.02))],fill=(196,140,74),width=max(2,int(s*.03)))
        for oy,col in [(.10,(255,170,200)),(-.28,(170,240,200)),(-.62,(255,240,200))]:
            d.ellipse([cx-s*.56,cy+oy*s-s*.30,cx+s*.56,cy+oy*s+s*.30],fill=col)
            for dx in (-.38,-.13,.13,.38):
                d.ellipse([cx+dx*s-s*.13,cy+oy*s+s*.14,cx+dx*s+s*.13,cy+oy*s+s*.40],fill=col)
        for ox,oy,col in [(-.30,-.72,(255,120,160)),(.05,-.82,(120,200,255)),(.32,-.66,(255,200,90)),(-.18,-.34,(255,255,255)),(.24,-.40,(255,120,160)),(-.05,.02,(120,200,255))]:
            d.line([(cx+ox*s,cy+oy*s),(cx+(ox+.09)*s,cy+(oy+.05)*s)],fill=col,width=max(3,int(s*.05)))
        d.ellipse([cx-s*.13,cy-s*1.02,cx+s*.13,cy-s*.76],fill=(220,50,70))
        d.arc([cx,cy-s*1.18,cx+s*.34,cy-s*.84],270,60,fill=(110,80,50),width=max(3,int(s*.045)))
        d.ellipse([cx-s*.07,cy-s*.96,cx-s*.01,cy-s*.88],fill=(255,180,190))
        for ox,oy in [(-.88,-.55),(.88,-.40),(-.92,.25),(.92,.35)]:
            d.polygon(star_pts(cx+ox*s,cy+oy*s,s*.13),fill=accent)
    elif kind == "sushi":
        # plate with rolls + nigiri + chopsticks
        d.ellipse([cx-s*1.02,cy+s*.18,cx+s*1.02,cy+s*.86],fill=(240,244,248),outline=(170,190,210),width=max(4,int(s*.05)))
        d.ellipse([cx-s*.86,cy+s*.30,cx+s*.86,cy+s*.74],fill=(220,232,242))
        for ox,oy in [(-.52,.28),(-.08,.40),(.38,.28)]:
            d.ellipse([cx+ox*s-s*.30,cy+oy*s-s*.30,cx+ox*s+s*.30,cy+oy*s+s*.30],fill=(46,62,54))
            d.ellipse([cx+ox*s-s*.22,cy+oy*s-s*.22,cx+ox*s+s*.22,cy+oy*s+s*.22],fill=(252,250,246))
            d.ellipse([cx+ox*s-s*.11,cy+oy*s-s*.11,cx+ox*s+s*.11,cy+oy*s+s*.11],fill=(255,150,130))
            d.ellipse([cx+ox*s-s*.05,cy+oy*s-s*.05,cx+ox*s+s*.05,cy+oy*s+s*.05],fill=(150,220,140))
        # nigiri pair above
        for ox,col in [(-.42,(255,150,130)),(.30,(255,190,120))]:
            rrs(d,[cx+ox*s-s*.34,cy-s*.42,cx+ox*s+s*.34,cy-s*.02],s*.16,fill=(252,250,246),outline=(220,214,200),width=max(3,int(s*.04)))
            rrs(d,[cx+ox*s-s*.38,cy-s*.62,cx+ox*s+s*.38,cy-s*.30],s*.15,fill=col)
            for i in range(3):
                d.line([(cx+ox*s-s*.22+i*s*.22,cy-s*.58),(cx+ox*s-s*.14+i*s*.22,cy-s*.36)],fill=(255,220,200),width=max(3,int(s*.045)))
        # chopsticks holding a roll
        d.line([(cx+s*.98,cy-s*1.02),(cx+s*.30,cy-s*.18)],fill=(150,104,66),width=max(5,int(s*.07)))
        d.line([(cx+s*.80,cy-s*1.06),(cx+s*.16,cy-s*.24)],fill=(170,122,76),width=max(5,int(s*.07)))
        # wasabi + ginger
        d.ellipse([cx-s*.92,cy-s*.30,cx-s*.62,cy-s*.02],fill=(140,210,120))
        d.ellipse([cx-s*.84,cy-s*.40,cx-s*.66,cy-s*.18],fill=(165,228,145))
        for i in range(3):
            d.ellipse([cx+s*.62+i*s*.12,cy-s*.16-i*s*.05,cx+s*.86+i*s*.12,cy+s*.04-i*s*.05],fill=(255,205,215))
    elif kind == "burger":
        # stacked burger
        d.ellipse([cx-s*.95,cy+s*.62,cx+s*.95,cy+s*.92],fill=(240,244,248),outline=(180,195,210),width=max(4,int(s*.05)))
        rrs(d,[cx-s*.72,cy+s*.42,cx+s*.72,cy+s*.70],s*.12,fill=(240,190,120))
        # lettuce frill
        for i in range(7):
            xx=cx-s*.72+i*s*.24
            d.ellipse([xx,cy+s*.28,xx+s*.30,cy+s*.52],fill=(140,220,120))
        # tomato + cheese
        rrs(d,[cx-s*.66,cy+s*.14,cx+s*.66,cy+s*.34],s*.09,fill=(235,90,80))
        d.polygon([(cx-s*.78,cy+s*.02),(cx+s*.78,cy+s*.02),(cx+s*.55,cy+s*.30),(cx+s*.30,cy+s*.10),(cx,cy+s*.34),(cx-s*.30,cy+s*.10),(cx-s*.58,cy+s*.28)],fill=(255,200,80))
        # patty
        rrs(d,[cx-s*.74,cy-s*.22,cx+s*.74,cy+s*.06],s*.13,fill=(140,88,54))
        for ox in (-.45,-.15,.18,.48):
            d.ellipse([cx+ox*s-s*.07,cy-s*.16,cx+ox*s+s*.07,cy-s*.04],fill=(116,70,42))
        # top bun dome
        d.pieslice([cx-s*.78,cy-s*1.02,cx+s*.78,cy+s*.10],180,360,fill=(245,200,130))
        d.pieslice([cx-s*.60,cy-s*.92,cx+s*.30,cy-s*.10],180,300,fill=(252,218,160))
        for ox,oy in [(-.42,-.62),(-.12,-.78),(.22,-.70),(.48,-.48),(-.55,-.38),(0,-.48)]:
            d.ellipse([cx+ox*s-s*.07,cy+oy*s-s*.035,cx+ox*s+s*.07,cy+oy*s+s*.035],fill=(255,246,220))
        # fries behind
        for i,ang in enumerate([-18,-6,8,20]):
            xx=cx+s*.72+i*s*.10
            d.line([(xx,cy+s*.30),(xx+_m.sin(_m.radians(ang))*s*.62,cy-s*.42)],fill=(255,214,110),width=max(6,int(s*.11)))
        d.polygon([(cx+s*.52,cy+s*.05),(cx+s*1.05,cy+s*.05),(cx+s*.95,cy+s*.66),(cx+s*.62,cy+s*.66)],fill=(220,70,70))
        for ox,oy in [(-.95,-.70),(-.80,-.25)]:
            d.polygon(star_pts(cx+ox*s,cy+oy*s,s*.13),fill=accent)
    elif kind == "pancake":
        # stack + syrup + butter + pan flip pancake above
        d.ellipse([cx-s*.92,cy+s*.58,cx+s*.92,cy+s*.92],fill=(240,244,248),outline=(180,195,210),width=max(4,int(s*.05)))
        for i,col in enumerate([(245,205,140),(240,196,128),(245,205,140)]):
            yy=cy+s*.52-i*s*.20
            d.ellipse([cx-s*.68,yy-s*.17,cx+s*.68,yy+s*.17],fill=col,outline=(214,168,100),width=max(3,int(s*.04)))
        # syrup drip
        d.ellipse([cx-s*.58,cy-s*.28,cx+s*.58,cy+s*.06],fill=(170,100,50))
        for dx,ln in [(-.42,.30),(-.12,.44),(.22,.34),(.46,.24)]:
            rrs(d,[cx+dx*s-s*.07,cy-s*.10,cx+dx*s+s*.07,cy+ln*s],s*.07,fill=(170,100,50))
        # butter
        d.polygon([(cx-s*.16,cy-s*.34),(cx+s*.20,cy-s*.42),(cx+s*.26,cy-s*.18),(cx-s*.10,cy-s*.10)],fill=(255,238,160),outline=(230,205,110),width=max(3,int(s*.04)))
        # flipping pancake + motion arcs
        d.ellipse([cx-s*.42,cy-s*1.02,cx+s*.42,cy-s*.66],fill=(245,205,140),outline=(214,168,100),width=max(3,int(s*.04)))
        d.ellipse([cx-s*.30,cy-s*.96,cx+s*.30,cy-s*.72],fill=(238,190,118))
        for r in (.62,.80):
            d.arc([cx-r*s,cy-s*1.05,cx+r*s,cy-s*.30],205,335,fill=accent,width=max(4,int(s*.05)))
        # berries
        for ox,oy in [(-.78,.52),(.72,.48),(.86,.62)]:
            d.ellipse([cx+ox*s-s*.10,cy+oy*s-s*.10,cx+ox*s+s*.10,cy+oy*s+s*.10],fill=(90,90,190))
            d.ellipse([cx+ox*s-s*.04,cy+oy*s-s*.06,cx+ox*s+s*.02,cy+oy*s],fill=(190,195,255))
    elif kind == "souppot":
        # pot with soup, ladle, steam, spice jars
        for ox in (-.35,0,.35):
            d.arc([cx+ox*s-s*.16,cy-s*1.05,cx+ox*s+s*.16,cy-s*.55],300,140,fill=(220,235,245),width=max(4,int(s*.06)))
        # ladle
        d.line([(cx+s*.30,cy-s*.30),(cx+s*.86,cy-s*.98)],fill=(170,180,190),width=max(6,int(s*.08)))
        d.ellipse([cx+s*.06,cy-s*.52,cx+s*.46,cy-s*.18],fill=(200,210,220),outline=(160,172,186),width=max(3,int(s*.04)))
        d.ellipse([cx+s*.13,cy-s*.46,cx+s*.39,cy-s*.24],fill=(245,160,80))
        # pot body
        d.polygon([(cx-s*.82,cy-s*.28),(cx+s*.82,cy-s*.28),(cx+s*.66,cy+s*.72),(cx-s*.66,cy+s*.72)],fill=(90,100,116))
        d.polygon([(cx-s*.82,cy-s*.28),(cx-s*.30,cy-s*.28),(cx-s*.40,cy+s*.72),(cx-s*.66,cy+s*.72)],fill=(116,128,146))
        rrs(d,[cx-s*.92,cy-s*.44,cx+s*.92,cy-s*.20],s*.10,fill=(70,80,96))
        d.ellipse([cx-s*.78,cy-s*.50,cx+s*.78,cy-s*.24],fill=(245,160,80))
        d.ellipse([cx-s*.55,cy-s*.46,cx+s*.10,cy-s*.30],fill=(252,186,110))
        for ox,oy,col in [(-.40,-.38,(235,110,80)),(.05,-.34,(150,220,140)),(.42,-.40,(255,220,130)),(-.08,-.42,(235,110,80))]:
            d.ellipse([cx+ox*s-s*.09,cy+oy*s-s*.055,cx+ox*s+s*.09,cy+oy*s+s*.055],fill=col)
        # handles + flame
        d.arc([cx-s*1.08,cy-s*.18,cx-s*.66,cy+s*.30],90,270,fill=(70,80,96),width=max(6,int(s*.09)))
        d.arc([cx+s*.66,cy-s*.18,cx+s*1.08,cy+s*.30],270,90,fill=(70,80,96),width=max(6,int(s*.09)))
        for ox,sc,col in [(-.36,.30,(255,140,60)),(0,.42,(255,170,70)),(.36,.30,(255,140,60))]:
            d.polygon([(cx+ox*s,cy+s*.98),(cx+(ox-sc*.5)*s,cy+s*.72),(cx+ox*s,cy+(0.98-sc)*s),(cx+(ox+sc*.5)*s,cy+s*.72)],fill=col)
        # spice jars sides
        for ox,col in [(-.98,(220,80,70)),(.98,(150,220,140))]:
            rrs(d,[cx+ox*s-s*.16,cy+s*.38,cx+ox*s+s*.16,cy+s*.78],s*.06,fill=(245,240,230),outline=(190,175,160),width=max(3,int(s*.04)))
            d.rectangle([cx+ox*s-s*.16,cy+s*.28,cx+ox*s+s*.16,cy+s*.40],fill=(120,90,60))
            d.ellipse([cx+ox*s-s*.10,cy+s*.50,cx+ox*s+s*.10,cy+s*.70],fill=col)
    elif kind == "cake":
        # tiered cake with piped heart + piping bag
        d.ellipse([cx-s*.98,cy+s*.66,cx+s*.98,cy+s*.96],fill=(240,244,248),outline=(180,195,210),width=max(4,int(s*.05)))
        d.rectangle([cx-s*.10,cy+s*.78,cx+s*.10,cy+s*.94],fill=(190,200,214))
        # bottom tier
        rrs(d,[cx-s*.78,cy+s*.18,cx+s*.78,cy+s*.72],s*.10,fill=(255,190,215))
        d.rectangle([cx-s*.78,cy+s*.18,cx+s*.78,cy+s*.34],fill=(255,240,248))
        for i in range(7):
            xx=cx-s*.66+i*s*.22
            d.ellipse([xx-s*.09,cy+s*.26,xx+s*.09,cy+s*.44],fill=(255,240,248))
        # top tier
        rrs(d,[cx-s*.55,cy-s*.34,cx+s*.55,cy+s*.20],s*.10,fill=(190,225,255))
        d.rectangle([cx-s*.55,cy-s*.34,cx+s*.55,cy-s*.18],fill=(255,240,248))
        for i in range(5):
            xx=cx-s*.44+i*s*.22
            d.ellipse([xx-s*.09,cy-s*.26,xx+s*.09,cy-s*.08],fill=(255,240,248))
        # piped heart on top tier
        d.polygon([(cx,cy+s*.10),(cx-s*.30,cy-s*.16),(cx-s*.16,cy-s*.30),(cx,cy-s*.18),(cx+s*.16,cy-s*.30),(cx+s*.30,cy-s*.16)],fill=(240,90,140))
        # dots row bottom tier
        for i in range(6):
            xx=cx-s*.55+i*s*.22
            d.ellipse([xx-s*.05,cy+s*.50,xx+s*.05,cy+s*.60],fill=(255,255,255))
        # cherry + candle sparkles
        d.ellipse([cx-s*.12,cy-s*.62,cx+s*.12,cy-s*.38],fill=(220,50,70))
        d.arc([cx,cy-s*.78,cx+s*.30,cy-s*.46],270,60,fill=(110,80,50),width=max(3,int(s*.045)))
        for ox,oy in [(-.88,-.55),(.88,-.62),(-.95,-.05)]:
            d.polygon(star_pts(cx+ox*s,cy+oy*s,s*.13),fill=accent)
        # piping bag top right
        d.polygon([(cx+s*.52,cy-s*.30),(cx+s*1.02,cy-s*1.02),(cx+s*.86,cy-s*.22)],fill=(255,240,248),outline=(220,190,205),width=max(3,int(s*.04)))
        d.polygon([(cx+s*.52,cy-s*.30),(cx+s*.72,cy-s*.52),(cx+s*.86,cy-s*.22)],fill=(200,205,215))
        d.ellipse([cx+s*.44,cy-s*.38,cx+s*.58,cy-s*.24],fill=(240,90,140))

    elif kind == "solitaire":
        for i, (dx, col, ch) in enumerate([(-0.52, (220,60,70), "A"), (0.0, (40,50,80), "K"), (0.52, (220,60,70), "Q")]):
            x = cx + dx * s; y = cy + (0.10 if i != 1 else -0.14) * s
            rrs(d, [x-s*.34, y-s*.52, x+s*.34, y+s*.52], s*.08, fill=(250,248,240), outline=(170,175,185), width=max(2,int(s*.03)))
            d.text((x-s*.20, y-s*.38), ch, font=font(max(8,int(s*.30))), fill=col, anchor="mm")
            d.polygon([(x, y+s*.02), (x-s*.14, y+s*.28), (x+s*.14, y+s*.28)], fill=col)
            d.ellipse([x-s*.09, y+s*.24, x+s*.09, y+s*.42], fill=col)
        d.arc([cx-s*.95, cy+s*.55, cx+s*.95, cy+s*1.15], 15, 165, fill=accent2, width=max(3,int(s*.06)))
    elif kind == "pokerhand":
        for i, (dx, ch) in enumerate([(-0.66,"10"),(-0.33,"J"),(0.0,"Q"),(0.33,"K"),(0.66,"A")]):
            x = cx + dx * s; y = cy + abs(dx) * s * 0.35
            rrs(d, [x-s*.26, y-s*.44, x+s*.26, y+s*.44], s*.07, fill=(250,248,240), outline=(170,175,185), width=max(2,int(s*.03)))
            d.text((x, y-s*.18), ch, font=font(max(8,int(s*.26))), fill=(40,50,80), anchor="mm")
            d.polygon(star_pts(x, y+s*.18, s*.13), fill=(220,60,70))
        for i in range(3):
            d.ellipse([cx-s*.30+i*s*.30-s*.14, cy+s*.62, cx-s*.30+i*s*.30+s*.14, cy+s*.90], fill=[(220,70,70),(70,130,220),(70,190,110)][i], outline=(255,255,255), width=max(2,int(s*.035)))
    elif kind == "blackjack":
        for i, (dx, ch, col) in enumerate([(-0.34, "A", (40,50,80)), (0.34, "K", (220,60,70))]):
            x = cx + dx * s; y = cy - s*.08
            rrs(d, [x-s*.36, y-s*.54, x+s*.36, y+s*.54], s*.08, fill=(250,248,240), outline=(170,175,185), width=max(2,int(s*.03)))
            d.text((x, y-s*.22), ch, font=font(max(9,int(s*.38))), fill=col, anchor="mm")
            d.polygon([(x, y+s*.08), (x-s*.15, y+s*.36), (x+s*.15, y+s*.36)], fill=col)
        rrs(d, [cx-s*.52, cy+s*.52, cx+s*.52, cy+s*.92], s*.14, fill=accent)
        d.text((cx, cy+s*.72), "21", font=font(max(9,int(s*.34))), fill=(60,44,10), anchor="mm")
    elif kind == "memorypairs":
        cols = [(255,170,90),(160,220,255),(190,255,190),(255,190,220)]
        for i in range(4):
            x = cx + (-0.48 if i % 2 == 0 else 0.48) * s
            y = cy + (-0.48 if i < 2 else 0.48) * s
            rrs(d, [x-s*.40, y-s*.40, x+s*.40, y+s*.40], s*.10, fill=cols[i], outline=(255,255,255), width=max(2,int(s*.035)))
            if i % 2 == 0:
                d.ellipse([x-s*.20, y-s*.20, x+s*.20, y+s*.20], fill=(255,255,255))
                d.ellipse([x-s*.08, y-s*.10, x-s*.01, y-s*.02], fill=(50,40,60))
                d.ellipse([x+s*.03, y-s*.10, x+s*.10, y-s*.02], fill=(50,40,60))
                d.arc([x-s*.12, y-s*.02, x+s*.12, y+s*.16], 15, 165, fill=(50,40,60), width=max(2,int(s*.04)))
            else:
                d.polygon(star_pts(x, y, s*.24), fill=(255,255,255))
    elif kind == "diceyacht":
        for i, (dx, dy, pips) in enumerate([(-0.48,-0.30,5),(0.48,-0.30,3),(0.0,0.52,6)]):
            x = cx + dx * s; y = cy + dy * s
            rrs(d, [x-s*.42, y-s*.42, x+s*.42, y+s*.42], s*.14, fill=(250,250,246), outline=(180,185,195), width=max(2,int(s*.035)))
            spots = [(-.2,-.2),(.2,-.2),(0,0),(-.2,.2),(.2,.2),(-.2,0),(.2,0)]
            order = [0,1,4,3,2,5,6][:pips] if pips != 6 else [0,1,5,6,3,4]
            for j in order:
                px, py = spots[j]
                d.ellipse([x+px*s-s*.075, y+py*s-s*.075, x+px*s+s*.075, y+py*s+s*.075], fill=(50,60,90))
        d.polygon([(cx-s*.95, cy+s*.95), (cx+s*.95, cy+s*.95), (cx+s*.62, cy+s*1.18), (cx-s*.62, cy+s*1.18)], fill=accent)
    elif kind == "bingo":
        rrs(d, [cx-s*.78, cy-s*.88, cx+s*.78, cy+s*.88], s*.10, fill=(250,248,240), outline=(200,180,170), width=max(2,int(s*.03)))
        rrs(d, [cx-s*.78, cy-s*.88, cx+s*.78, cy-s*.52], s*.10, fill=(220,70,90))
        d.text((cx, cy-s*.70), "BINGO", font=font(max(8,int(s*.26))), fill=(255,255,255), anchor="mm")
        nums = ["7","23","41","58","3","19","35","66","12","47","52","71"]
        for i, n in enumerate(nums):
            x = cx + (-0.52 + (i % 4) * 0.35) * s
            y = cy + (-0.28 + (i // 4) * 0.42) * s
            if i in (0, 5, 10):
                d.ellipse([x-s*.16, y-s*.16, x+s*.16, y+s*.16], fill=accent2)
            d.text((x, y), n, font=font(max(7,int(s*.20))), fill=(70,50,60), anchor="mm")
    elif kind == "chessmate":
        for r in range(4):
            for c in range(4):
                col = (240,230,210) if (r+c) % 2 == 0 else (120,95,80)
                d.rectangle([cx-s*.84+c*s*.42, cy-s*.84+r*s*.42, cx-s*.84+(c+1)*s*.42, cy-s*.84+(r+1)*s*.42], fill=col)
        d.rectangle([cx-s*.84, cy-s*.84, cx+s*.84, cy+s*.84], outline=(80,60,45), width=max(3,int(s*.05)))
        # white queen
        qx, qy = cx-s*.42, cy+s*.42
        d.polygon([(qx-s*.26,qy+s*.30),(qx-s*.20,qy-s*.22),(qx-s*.06,qy+s*.02),(qx,qy-s*.34),(qx+s*.06,qy+s*.02),(qx+s*.20,qy-s*.22),(qx+s*.26,qy+s*.30)], fill=(252,252,248), outline=(90,80,70), width=max(2,int(s*.03)))
        d.rectangle([qx-s*.26,qy+s*.30,qx+s*.26,qy+s*.42], fill=(252,252,248), outline=(90,80,70), width=max(2,int(s*.03)))
        # black king
        kx, ky = cx+s*.42, cy-s*.42
        d.polygon([(kx-s*.24,ky+s*.34),(kx-s*.18,ky-s*.16),(kx+s*.18,ky-s*.16),(kx+s*.24,ky+s*.34)], fill=(45,42,55))
        d.rectangle([kx-s*.05,ky-s*.48,kx+s*.05,ky-s*.20], fill=(45,42,55))
        d.rectangle([kx-s*.14,ky-s*.40,kx+s*.14,ky-s*.30], fill=(45,42,55))
        d.polygon(star_pts(cx+s*.78, cy+s*.72, s*.20), fill=accent)
    elif kind == "checkers":
        for r in range(4):
            for c in range(4):
                col = (245,225,195) if (r+c) % 2 == 0 else (150,95,60)
                d.rectangle([cx-s*.84+c*s*.42, cy-s*.84+r*s*.42, cx-s*.84+(c+1)*s*.42, cy-s*.84+(r+1)*s*.42], fill=col)
        d.rectangle([cx-s*.84, cy-s*.84, cx+s*.84, cy+s*.84], outline=(100,65,40), width=max(3,int(s*.05)))
        for (gx, gy, col) in [(0,3,(220,60,60)),(1,2,(60,60,75)),(2,1,(60,60,75)),(3,0,(255,220,120))]:
            x = cx-s*.84+(gx+0.5)*s*.42; y = cy-s*.84+(gy+0.5)*s*.42
            d.ellipse([x-s*.17,y-s*.17,x+s*.17,y+s*.17], fill=col, outline=(255,255,255), width=max(2,int(s*.03)))
            d.ellipse([x-s*.10,y-s*.10,x+s*.10,y+s*.10], outline=(255,255,255), width=max(2,int(s*.03)))
        d.arc([cx-s*.62, cy-s*.62, cx+s*.62, cy+s*.62], 200, 340, fill=accent2, width=max(3,int(s*.06)))
    elif kind == "reversi":
        for r in range(4):
            for c in range(4):
                d.rectangle([cx-s*.84+c*s*.42, cy-s*.84+r*s*.42, cx-s*.84+(c+1)*s*.42, cy-s*.84+(r+1)*s*.42], fill=(62,150,92), outline=(40,110,66), width=max(2,int(s*.025)))
        stones = [(1,1,(45,45,55)),(2,1,(250,250,246)),(1,2,(250,250,246)),(2,2,(45,45,55)),(0,0,(250,250,246)),(3,3,(45,45,55))]
        for (gx, gy, col) in stones:
            x = cx-s*.84+(gx+0.5)*s*.42; y = cy-s*.84+(gy+0.5)*s*.42
            d.ellipse([x-s*.18,y-s*.18,x+s*.18,y+s*.18], fill=col, outline=(30,80,50), width=max(2,int(s*.03)))
            d.ellipse([x-s*.10,y-s*.13,x-s*.02,y-s*.05], fill=(255,255,255))
    elif kind == "fourrow":
        rrs(d, [cx-s*.88, cy-s*.80, cx+s*.88, cy+s*.88], s*.10, fill=(50,90,180), outline=(35,65,140), width=max(3,int(s*.04)))
        cols = [(255,210,80),(255,110,110),(255,210,80),(255,110,110)]
        for r in range(4):
            for c in range(4):
                x = cx-s*.63+c*s*.42; y = cy-s*.55+r*s*.42
                col = (235,242,250)
                if r == 3:
                    col = cols[c]
                elif r == 2 and c == 3:
                    col = cols[3]
                d.ellipse([x-s*.17,y-s*.17,x+s*.17,y+s*.17], fill=col)
                d.ellipse([x-s*.09,y-s*.13,x-s*.01,y-s*.05], fill=(255,255,255))
        d.ellipse([cx+s*.45, cy-s*1.18, cx+s*.85, cy-s*.78], fill=(255,110,110), outline=(255,255,255), width=max(2,int(s*.03)))

    elif kind == "mancala":
        rrs(d, [cx-s*.95, cy-s*.62, cx+s*.95, cy+s*.62], s*.30, fill=(150,100,58), outline=(110,70,38), width=max(3,int(s*.04)))
        for r in range(2):
            for c in range(4):
                x = cx-s*.56+c*s*.37; y = cy-s*.30+r*s*.60
                d.ellipse([x-s*.15,y-s*.15,x+s*.15,y+s*.15], fill=(105,66,36), outline=(80,48,24), width=max(2,int(s*.03)))
                d.ellipse([x-s*.06,y-s*.08,x+s*.02,y], fill=accent)
                d.ellipse([x+s*.01,y+s*.02,x+s*.09,y+s*.10], fill=accent2)
        for sx in (-1,1):
            x = cx+sx*s*.80
            d.ellipse([x-s*.12,cy-s*.34,x+s*.12,cy+s*.34], fill=(105,66,36), outline=(80,48,24), width=max(2,int(s*.03)))
            d.ellipse([x-s*.05,cy-s*.10,x+s*.03,cy-s*.02], fill=accent)
            d.ellipse([x-s*.02,cy+s*.06,x+s*.06,cy+s*.14], fill=accent2)
    elif kind == "mahjong":
        for (ox, oy, col) in [(-.34,.18,(210,225,215)),(0,-.06,(245,248,240)),(.34,.18,(255,240,210))]:
            x = cx+ox*s; y = cy+oy*s
            rrs(d, [x-s*.30,y-s*.44,x+s*.30,y+s*.44], s*.08, fill=col, outline=(60,110,96), width=max(3,int(s*.04)))
        x = cx; y = cy-s*.06
        d.ellipse([x-s*.16,y-s*.30,x+s*.16,y+s*.02], outline=(200,60,60), width=max(3,int(s*.05)))
        d.ellipse([x-s*.07,y-s*.21,x+s*.07,y-s*.07], fill=(60,140,90))
        d.line([x-s*.14,y+s*.24,x+s*.14,y+s*.24], fill=(50,90,170), width=max(3,int(s*.05)))
        d.line([x,y+s*.12,x,y+s*.36], fill=(50,90,170), width=max(3,int(s*.05)))
    elif kind == "rummy":
        for i, ang in enumerate((-18,0,18)):
            x = cx+(i-1)*s*.42; y = cy+abs(i-1)*s*.10
            rrs(d, [x-s*.30,y-s*.46,x+s*.30,y+s*.46], s*.08, fill=(250,250,246), outline=(90,110,150), width=max(3,int(s*.04)))
        cols = [(200,60,60),(40,40,55),(200,60,60)]
        for i in range(3):
            x = cx+(i-1)*s*.42; y = cy+abs(i-1)*s*.10
            d.polygon([(x,y-s*.20),(x+s*.14,y),(x,y+s*.20),(x-s*.14,y)], fill=cols[i])
            d.ellipse([x-s*.05,y+s*.24,x+s*.05,y+s*.34], fill=cols[i])
    elif kind == "backgammon":
        rrs(d, [cx-s*.92, cy-s*.66, cx+s*.92, cy+s*.66], s*.08, fill=(170,120,76), outline=(110,72,40), width=max(3,int(s*.04)))
        for c in range(6):
            x = cx-s*.78+c*s*.31
            col = (120,60,40) if c % 2 == 0 else (240,226,200)
            d.polygon([(x-s*.13,cy-s*.60),(x+s*.13,cy-s*.60),(x,cy-s*.06)], fill=col)
            d.polygon([(x-s*.13,cy+s*.60),(x+s*.13,cy+s*.60),(x,cy+s*.06)], fill=col)
        for (gx, gy, col) in [(-.78,-.44,(250,248,240)),(-.47,.44,(45,40,50)),(.16,-.44,(45,40,50)),(.47,.44,(250,248,240))]:
            x = cx+gx*s; y = cy+gy*s
            d.ellipse([x-s*.13,y-s*.13,x+s*.13,y+s*.13], fill=col, outline=(90,60,35), width=max(2,int(s*.03)))
    elif kind == "tictactoe":
        rrs(d, [cx-s*.80, cy-s*.80, cx+s*.80, cy+s*.80], s*.10, fill=(245,246,252), outline=(90,90,170), width=max(3,int(s*.04)))
        for t in (-.27,.27):
            d.line([cx+t*s,cy-s*.74,cx+t*s,cy+s*.74], fill=(90,90,170), width=max(3,int(s*.05)))
            d.line([cx-s*.74,cy+t*s,cx+s*.74,cy+t*s], fill=(90,90,170), width=max(3,int(s*.05)))
        for (gx, gy) in [(-.53,-.53),(0,0),(.53,.53)]:
            x = cx+gx*s; y = cy+gy*s; r = s*.17
            d.line([x-r,y-r,x+r,y+r], fill=(220,70,70), width=max(3,int(s*.07)))
            d.line([x-r,y+r,x+r,y-r], fill=(220,70,70), width=max(3,int(s*.07)))
        for (gx, gy) in [(.53,-.53),(-.53,.53)]:
            x = cx+gx*s; y = cy+gy*s
            d.ellipse([x-s*.17,y-s*.17,x+s*.17,y+s*.17], outline=(50,140,200), width=max(3,int(s*.06)))
    elif kind == "constellation":
        pts = [(-.75,.45),(-.40,-.10),(-.05,.25),(.25,-.45),(.55,.05),(.80,-.35)]
        for i in range(len(pts)-1):
            d.line([cx+pts[i][0]*s,cy+pts[i][1]*s,cx+pts[i+1][0]*s,cy+pts[i+1][1]*s], fill=accent2, width=max(2,int(s*.035)))
        for (gx, gy) in pts:
            x = cx+gx*s; y = cy+gy*s
            d.polygon(star_pts(x, y, s*.17), fill=accent)
            d.ellipse([x-s*.05,y-s*.05,x+s*.05,y+s*.05], fill=(255,255,255))
        for (gx, gy) in [(-.85,-.65),(.05,-.80),(.85,.55),(-.15,.75)]:
            d.ellipse([cx+gx*s-s*.04,cy+gy*s-s*.04,cx+gx*s+s*.04,cy+gy*s+s*.04], fill=(220,230,255))
    elif kind == "calligraphy":
        rrs(d, [cx-s*.78, cy-s*.82, cx+s*.78, cy+s*.82], s*.06, fill=(250,244,228), outline=(190,170,140), width=max(3,int(s*.04)))
        d.line([cx-s*.45,cy-s*.45,cx+s*.45,cy-s*.45], fill=(45,45,60), width=max(4,int(s*.11)))
        d.line([cx,cy-s*.62,cx,cy+s*.30], fill=(45,45,60), width=max(4,int(s*.11)))
        d.line([cx-s*.40,cy+s*.05,cx+s*.40,cy+s*.05], fill=(45,45,60), width=max(3,int(s*.08)))
        d.line([cx,cy+s*.30,cx-s*.42,cy+s*.62], fill=(45,45,60), width=max(3,int(s*.09)))
        d.line([cx,cy+s*.30,cx+s*.42,cy+s*.62], fill=(45,45,60), width=max(3,int(s*.09)))
        rrs(d, [cx+s*.42, cy+s*.42, cx+s*.66, cy+s*.66], s*.03, fill=(200,60,50))
    elif kind == "colornumber":
        cols = [(250,120,160),(120,200,120),(120,180,250),(255,220,120)]
        for r in range(4):
            for c in range(4):
                x0 = cx-s*.80+c*s*.40; y0 = cy-s*.80+r*s*.40
                col = cols[(r*2+c) % 4] if (r+c) % 3 else (250,250,246)
                d.rectangle([x0,y0,x0+s*.40,y0+s*.40], fill=col, outline=(90,130,90), width=max(2,int(s*.025)))
        for (gx, gy) in [(-.60,-.60),(.20,-.20),(-.20,.60)]:
            x = cx+gx*s; y = cy+gy*s
            for k in range(5):
                a = k*1.2566
                d.ellipse([x+_m.cos(a)*s*.13-s*.09,y+_m.sin(a)*s*.13-s*.09,x+_m.cos(a)*s*.13+s*.09,y+_m.sin(a)*s*.13+s*.09], fill=(255,150,190))
            d.ellipse([x-s*.08,y-s*.08,x+s*.08,y+s*.08], fill=(255,220,110))
    elif kind == "pixelart":
        pat = ["01100110","11111111","11111111","01111110","00111100","00011000"]
        cols = [(250,110,140),(255,170,190)]
        cell = s*.27
        for r, row in enumerate(pat):
            for c, ch in enumerate(row):
                x0 = cx-s*1.08+c*cell; y0 = cy-s*.81+r*cell
                col = cols[(r+c) % 2] if ch == "1" else (70,64,120)
                d.rectangle([x0,y0,x0+cell,y0+cell], fill=col, outline=(40,36,80), width=max(1,int(s*.015)))
    elif kind == "sequencer":
        rrs(d, [cx-s*.95, cy-s*.70, cx+s*.95, cy+s*.70], s*.08, fill=(40,38,80), outline=(110,105,190), width=max(3,int(s*.04)))
        cols = [(255,120,120),(255,190,110),(255,240,140),(140,240,170),(130,200,255)]
        on = {(0,3),(1,2),(2,1),(3,2),(4,0),(5,1),(6,2),(7,3)}
        for r in range(5):
            for c in range(8):
                x0 = cx-s*.84+c*s*.21; y0 = cy-s*.58+r*s*.24
                col = cols[r] if (c, 4-r) in on else (78,74,130)
                rrs(d, [x0,y0,x0+s*.17,y0+s*.19], s*.04, fill=col)

    elif kind == "drumpads":
        cols=[(255,110,110),(255,190,90),(130,230,255),(170,255,170)]
        for i in range(4):
            x=cx+(i%2-0.5)*s*1.05; y=cy+(i//2-0.5)*s*1.05
            rrs(d,[x-s*.46,y-s*.46,x+s*.46,y+s*.46],s*.14,fill=cols[i],outline=(255,255,255),width=max(2,int(s*.04)))
            d.ellipse([x-s*.16,y-s*.16,x+s*.16,y+s*.16],fill=(255,255,255))
        d.line([(cx-s*.85,cy-s*1.05),(cx-s*.25,cy-s*.45)],fill=(255,230,180),width=max(3,int(s*.07)))
        d.line([(cx+s*.85,cy-s*1.05),(cx+s*.25,cy-s*.45)],fill=(255,230,180),width=max(3,int(s*.07)))
        d.ellipse([cx-s*.95,cy-s*1.18,cx-s*.75,cy-s*.98],fill=accent)
        d.ellipse([cx+s*.75,cy-s*1.18,cx+s*.95,cy-s*.98],fill=accent)
    elif kind == "pianotrainer":
        rrs(d,[cx-s*.98,cy-s*.62,cx+s*.98,cy+s*.78],s*.08,fill=(245,242,235),outline=(70,70,90),width=max(3,int(s*.04)))
        for i in range(8):
            x=cx-s*.98+i*s*.245
            d.line([(x,cy-s*.05),(x,cy+s*.78)],fill=(150,150,165),width=max(2,int(s*.025)))
        for i in [0,1,3,4,5]:
            x=cx-s*.86+i*s*.245
            rrs(d,[x,cy-s*.62,x+s*.14,cy+s*.18],s*.03,fill=(35,35,50))
        rrs(d,[cx+s*.02,cy+s*.08,cx+s*.24,cy+s*.78],s*.03,fill=accent)
        for i in range(5):
            y=cy-s*1.02+i*s*.14
            d.line([(cx-s*.85,y),(cx+s*.85,y)],fill=(255,255,255),width=max(2,int(s*.03)))
        d.ellipse([cx+s*.08,cy-s*.88,cx+s*.34,cy-s*.68],fill=accent2)
        d.line([(cx+s*.34,cy-s*.78),(cx+s*.34,cy-s*1.22)],fill=(255,255,255),width=max(3,int(s*.04)))
    elif kind == "guitar":
        d.ellipse([cx-s*.78,cy+s*.02,cx+s*.28,cy+s*1.02],fill=(196,120,62))
        d.ellipse([cx-s*.62,cy-s*.42,cx+s*.34,cy+s*.58],fill=(214,140,74))
        d.ellipse([cx-s*.34,cy-s*.08,cx+s*.10,cy+s*.36],fill=(70,42,26))
        d.polygon([(cx+s*.02,cy-s*.30),(cx+s*.78,cy-s*1.02),(cx+s*.98,cy-s*.82),(cx+s*.24,cy-s*.06)],fill=(140,92,52))
        for i in range(3):
            off=(i-1)*s*.07
            d.line([(cx-s*.30+off,cy+s*.78),(cx+s*.84+off,cy-s*.88)],fill=(255,240,200),width=max(2,int(s*.022)))
        for i in range(3):
            x=cx+s*(.62+i*.16); y=cy-s*(.82+i*.10)
            d.ellipse([x-s*.07,y-s*.07,x+s*.07,y+s*.07],fill=accent)
    elif kind == "dancer":
        d.ellipse([cx-s*.22,cy-s*1.08,cx+s*.22,cy-s*.64],fill=(255,214,180))
        d.arc([cx-s*.26,cy-s*1.14,cx+s*.26,cy-s*.60],180,360,fill=(90,50,90),width=max(4,int(s*.10)))
        d.polygon([(cx,cy-s*.62),(cx-s*.62,cy+s*.42),(cx+s*.62,cy+s*.42)],fill=accent2)
        d.polygon([(cx,cy-s*.62),(cx-s*.40,cy+s*.42),(cx+s*.40,cy+s*.42)],fill=accent)
        d.line([(cx-s*.10,cy-s*.48),(cx-s*.88,cy-s*.88)],fill=(255,214,180),width=max(4,int(s*.11)))
        d.line([(cx+s*.10,cy-s*.48),(cx+s*.88,cy-s*.70)],fill=(255,214,180),width=max(4,int(s*.11)))
        d.line([(cx-s*.18,cy+s*.42),(cx-s*.55,cy+s*1.02)],fill=(255,214,180),width=max(4,int(s*.11)))
        d.line([(cx+s*.18,cy+s*.42),(cx+s*.72,cy+s*.86)],fill=(255,214,180),width=max(4,int(s*.11)))
        for dx,dy in [(-.95,-.2),(.95,-.35),(-.8,.75),(.85,.45)]:
            d.polygon(star_pts(cx+dx*s,cy+dy*s,s*.14),fill=accent)
    elif kind == "conductor":
        d.ellipse([cx-s*.24,cy-s*1.02,cx+s*.24,cy-s*.54],fill=(255,214,180))
        d.polygon([(cx-s*.42,cy+s*1.0),(cx-s*.30,cy-s*.48),(cx+s*.30,cy-s*.48),(cx+s*.42,cy+s*1.0)],fill=(44,44,72))
        d.polygon([(cx,cy-s*.48),(cx-s*.16,cy+s*.05),(cx+s*.16,cy+s*.05)],fill=(255,255,255))
        d.polygon([(cx-s*.16,cy-s*.34),(cx+s*.16,cy-s*.34),(cx,cy-s*.18)],fill=accent)
        d.line([(cx+s*.24,cy-s*.30),(cx+s*.92,cy-s*.96)],fill=(255,214,180),width=max(4,int(s*.10)))
        d.line([(cx+s*.78,cy-s*.82),(cx+s*1.08,cy-s*1.22)],fill=(255,255,255),width=max(3,int(s*.045)))
        d.line([(cx-s*.24,cy-s*.30),(cx-s*.88,cy+s*.10)],fill=(255,214,180),width=max(4,int(s*.10)))
        for dx,dy in [(-.95,-.85),(-.75,-.45),(.55,.55),(-.6,.75)]:
            d.ellipse([cx+dx*s-s*.10,cy+dy*s-s*.08,cx+dx*s+s*.10,cy+dy*s+s*.08],fill=accent2)
            d.line([(cx+(dx+.10)*s,cy+dy*s),(cx+(dx+.10)*s,cy+(dy-.34)*s)],fill=accent2,width=max(2,int(s*.035)))
    elif kind == "origami":
        d.polygon([(cx-s*.95,cy+s*.55),(cx,cy-s*.15),(cx+s*.95,cy+s*.55),(cx+s*.35,cy+s*.55),(cx,cy+s*.95),(cx-s*.35,cy+s*.55)],fill=(250,248,242),outline=(190,180,160))
        d.polygon([(cx,cy-s*.15),(cx+s*.55,cy-s*1.02),(cx+s*.78,cy-s*.92),(cx+s*.30,cy+s*.10)],fill=accent)
        d.polygon([(cx+s*.55,cy-s*1.02),(cx+s*1.02,cy-s*.82),(cx+s*.72,cy-s*.72)],fill=accent2)
        d.polygon([(cx-s*.95,cy+s*.55),(cx-s*.25,cy-s*.55),(cx,cy-s*.15)],fill=(240,232,216))
        d.line([(cx-s*.95,cy+s*.55),(cx+s*.95,cy+s*.55)],fill=(190,180,160),width=max(2,int(s*.03)))
        d.line([(cx,cy-s*.15),(cx,cy+s*.95)],fill=(190,180,160),width=max(2,int(s*.03)))
    elif kind == "pottery":
        d.ellipse([cx-s*.85,cy+s*.62,cx+s*.85,cy+s*1.0],fill=(90,90,105))
        d.rectangle([cx-s*.14,cy+s*.82,cx+s*.14,cy+s*1.12],fill=(70,70,85))
        pts=[(cx-s*.34,cy-s*.92),(cx+s*.34,cy-s*.92),(cx+s*.42,cy-s*.62),(cx+s*.72,cy-s*.05),(cx+s*.62,cy+s*.62),(cx-s*.62,cy+s*.62),(cx-s*.72,cy-s*.05),(cx-s*.42,cy-s*.62)]
        d.polygon(pts,fill=(206,122,78))
        d.ellipse([cx-s*.36,cy-s*1.02,cx+s*.36,cy-s*.82],fill=(150,84,52))
        d.ellipse([cx-s*.24,cy-s*.97,cx+s*.24,cy-s*.87],fill=(90,50,32))
        for i,yy in enumerate([-.38,-.05,.28]):
            d.arc([cx-s*.66,cy+yy*s-s*.18,cx+s*.66,cy+yy*s+s*.18],0,180,fill=accent if i%2==0 else accent2,width=max(3,int(s*.055)))
        d.ellipse([cx-s*.48,cy-s*.30,cx-s*.28,cy+s*.25],fill=(235,165,115))
    elif kind == "beads":
        cols=[(255,120,120),(255,210,110),(245,245,250),(150,230,255),(255,170,220),(170,255,190)]
        import math as _mm
        for i in range(12):
            a=_mm.pi*(0.08+0.84*i/11.0)
            x=cx+_mm.cos(a)*s*.88; y=cy-s*.72+_mm.sin(a)*s*1.35
            r=s*.16
            d.ellipse([x-r,y-r,x+r,y+r],fill=cols[i%3],outline=(255,255,255),width=max(2,int(s*.025)))
            d.ellipse([x-r*.45,y-r*.55,x-r*.05,y-r*.15],fill=(255,255,255))
        d.polygon(star_pts(cx,cy+s*.86,s*.22),fill=accent)
    elif kind == "quilt":
        cols=[(255,140,140),(255,220,150),(160,230,190),(150,200,255),(255,180,220),(250,245,230)]
        n=4; cell=s*1.72/n
        for r in range(n):
            for c in range(n):
                cc=c if c<2 else 3-c
                x0=cx-s*.86+c*cell; y0=cy-s*.86+r*cell
                rrs(d,[x0+2,y0+2,x0+cell-2,y0+cell-2],s*.03,fill=cols[(r*2+cc)%len(cols)],outline=(255,255,255),width=max(2,int(s*.022)))
        d.line([(cx,cy-s*.95),(cx,cy+s*.95)],fill=accent,width=max(3,int(s*.05)))
    elif kind == "stainedglass":
        cols=[(255,110,110),(255,210,110),(130,220,255),(170,255,180),(210,160,255)]
        # arched window panes grid clipped roughly by arch shape rows
        rows=[(0.42,-0.95),(0.68,-0.55),(0.82,-0.12),(0.82,0.32),(0.68,0.72)]
        for ri,(half,yy) in enumerate(rows):
            n=3 if ri>0 else 2
            for c in range(n):
                x0=cx-half*s+c*(2*half*s/n); x1=cx-half*s+(c+1)*(2*half*s/n)
                rrs(d,[x0+3,cy+yy*s,x1-3,cy+(yy+0.40)*s],s*.04,fill=cols[(ri+c)%len(cols)],outline=(40,38,70),width=max(3,int(s*.04)))
        d.arc([cx-s*.86,cy-s*1.12,cx+s*.86,cy+s*.55],180,360,fill=(40,38,70),width=max(4,int(s*.07)))
        d.line([(cx-s*.86,cy-s*.28),(cx-s*.86,cy+s*1.08)],fill=(40,38,70),width=max(4,int(s*.07)))
        d.line([(cx+s*.86,cy-s*.28),(cx+s*.86,cy+s*1.08)],fill=(40,38,70),width=max(4,int(s*.07)))
        d.line([(cx-s*.86,cy+s*1.08),(cx+s*.86,cy+s*1.08)],fill=(40,38,70),width=max(4,int(s*.07)))
        d.polygon(star_pts(cx,cy-s*.72,s*.20),fill=(255,240,170))

    elif kind == "marketstall":
        for i in range(5):
            col=(200,70,60) if i%2==0 else (250,240,220)
            x0=cx-s*.95+i*s*.38
            d.polygon([(x0,cy-s*.55),(x0+s*.38,cy-s*.55),(x0+s*.30,cy-s*.95),(x0+s*.08,cy-s*.95)],fill=col)
        d.rectangle([cx-s*.82,cy-s*.55,cx-s*.70,cy+s*.85],fill=(110,72,44))
        d.rectangle([cx+s*.70,cy-s*.55,cx+s*.82,cy+s*.85],fill=(110,72,44))
        rrs(d,[cx-s*.90,cy+s*.18,cx+s*.90,cy+s*.48],s*.05,fill=(140,92,54),outline=(90,58,34),width=max(2,int(s*.03)))
        for dx,col in [(-.55,(240,180,70)),(-.18,(200,80,70)),(.18,(150,210,120)),(.55,(170,150,255))]:
            d.ellipse([cx+dx*s-s*.17,cy-s*.30,cx+dx*s+s*.17,cy+s*.10],fill=col)
            d.ellipse([cx+dx*s-s*.06,cy-s*.42,cx+dx*s+s*.06,cy-s*.26],fill=(90,140,70))
        for dx in [-.55,0,.55]:
            d.ellipse([cx+dx*s-s*.15,cy+s*.55,cx+dx*s+s*.15,cy+s*.85],fill=accent,outline=(160,110,40),width=max(2,int(s*.025)))
            d.text((cx+dx*s,cy+s*.70),"$",font=font(max(10,int(s*.34))),fill=(140,90,20),anchor="mm")
    elif kind == "treasuremap":
        rrs(d,[cx-s*.95,cy-s*.78,cx+s*.95,cy+s*.78],s*.08,fill=(240,222,180),outline=(170,130,80),width=max(3,int(s*.04)))
        for i in range(6):
            x=cx-s*.75+i*s*.16; y=cy+s*.35-_m.sin(i*1.1)*s*.28
            d.ellipse([x-s*.035,y-s*.035,x+s*.035,y+s*.035],fill=(140,100,60))
        for dx,dy in [(-.65,-.45),(.55,.45),(-.25,.55)]:
            d.line([(cx+dx*s,cy+dy*s+s*.28),(cx+dx*s,cy+dy*s-s*.05)],fill=(110,76,44),width=max(3,int(s*.06)))
            for a in range(5):
                ang=-2.6+a*0.65
                d.line([(cx+dx*s,cy+dy*s-s*.05),(cx+dx*s+_m.cos(ang)*s*.30,cy+dy*s-s*.05+_m.sin(ang)*s*.20)],fill=(70,160,90),width=max(3,int(s*.045)))
        for dx,dy in [(.42,-.42)]:
            wdt=max(4,int(s*.09))
            d.line([(cx+dx*s-s*.22,cy+dy*s-s*.22),(cx+dx*s+s*.22,cy+dy*s+s*.22)],fill=(210,50,45),width=wdt)
            d.line([(cx+dx*s+s*.22,cy+dy*s-s*.22),(cx+dx*s-s*.22,cy+dy*s+s*.22)],fill=(210,50,45),width=wdt)
        d.ellipse([cx+s*.58,cy-s*.72,cx+s*.88,cy-s*.42],outline=(150,110,60),width=max(3,int(s*.04)))
        d.polygon([(cx+s*.73,cy-s*.70),(cx+s*.79,cy-s*.57),(cx+s*.73,cy-s*.44),(cx+s*.67,cy-s*.57)],fill=(210,50,45))
    elif kind == "longship":
        d.polygon([(cx-s*.95,cy+s*.30),(cx+s*.95,cy+s*.30),(cx+s*.62,cy+s*.78),(cx-s*.62,cy+s*.78)],fill=(120,78,46))
        d.rectangle([cx-s*.95,cy+s*.16,cx+s*.95,cy+s*.34],fill=(150,98,58))
        d.arc([cx+s*.62,cy-s*.55,cx+s*1.05,cy+s*.32],270,90,fill=(150,98,58),width=max(4,int(s*.11)))
        d.polygon([(cx+s*.86,cy-s*.62),(cx+s*1.08,cy-s*.40),(cx+s*.80,cy-s*.34)],fill=accent)
        d.line([(cx,cy+s*.20),(cx,cy-s*1.0)],fill=(90,60,36),width=max(4,int(s*.07)))
        for i in range(5):
            col=(210,70,60) if i%2==0 else (250,244,230)
            x0=cx-s*.55+i*s*.22
            d.rectangle([x0,cy-s*.95,x0+s*.22,cy-s*.08],fill=col)
        d.line([(cx-s*.58,cy-s*.98),(cx+s*.58,cy-s*.98)],fill=(90,60,36),width=max(3,int(s*.05)))
        for i in range(4):
            dx=-.66+i*.44
            d.ellipse([cx+dx*s-s*.15,cy+s*.30,cx+dx*s+s*.15,cy+s*.60],fill=accent2 if i%2==0 else accent,outline=(90,60,36),width=max(2,int(s*.03)))
        for dx,dy in [(-.7,1.02),(0,1.08),(.7,1.02)]:
            d.arc([cx+dx*s-s*.28,cy+dy*s-s*.16,cx+dx*s+s*.28,cy+dy*s+s*.16],0,180,fill=(170,225,245),width=max(3,int(s*.05)))
    elif kind == "katana":
        for dx in [-.72,-.36,0,.36,.72]:
            d.rectangle([cx+dx*s-s*.07,cy-s*.95,cx+dx*s+s*.07,cy+s*1.0],fill=(96,168,92))
            for yy in [-.55,-.05,.45]:
                d.line([(cx+dx*s-s*.08,cy+yy*s),(cx+dx*s+s*.08,cy+yy*s)],fill=(70,130,66),width=max(2,int(s*.03)))
            d.polygon([(cx+dx*s,cy-s*.95),(cx+dx*s+s*.34,cy-s*1.18),(cx+dx*s+s*.10,cy-s*.82)],fill=(130,200,110))
        d.line([(cx-s*.95,cy+s*.72),(cx+s*.55,cy-s*.78)],fill=(225,232,240),width=max(5,int(s*.13)))
        d.line([(cx-s*.95,cy+s*.72),(cx+s*.55,cy-s*.78)],fill=(255,255,255),width=max(2,int(s*.05)))
        d.polygon([(cx+s*.55,cy-s*.78),(cx+s*.78,cy-s*.98),(cx+s*.66,cy-s*.62)],fill=(225,232,240))
        d.ellipse([cx-s*.86,cy+s*.56,cx-s*.60,cy+s*.82],fill=(60,50,70))
        d.line([(cx-s*.78,cy+s*.72),(cx-s*1.08,cy+s*1.02)],fill=(40,34,52),width=max(5,int(s*.12)))
        for i in range(3):
            t=i*0.14
            d.line([(cx-(.80+t)*s,cy+(.76+t)*s),(cx-(.70+t)*s,cy+(.66+t)*s)],fill=accent2,width=max(2,int(s*.035)))
    elif kind == "lasso":
        d.ellipse([cx-s*.78,cy-s*1.0,cx+s*.78,cy+s*.30],outline=(222,184,120),width=max(5,int(s*.11)))
        d.ellipse([cx-s*.78,cy-s*1.0,cx+s*.78,cy+s*.30],outline=(190,148,88),width=max(2,int(s*.04)))
        d.line([(cx+s*.55,cy+s*.18),(cx+s*.95,cy+s*.95)],fill=(222,184,120),width=max(4,int(s*.08)))
        # steer head
        d.ellipse([cx-s*.42,cy-s*.62,cx+s*.42,cy+s*.18],fill=(245,238,228))
        d.ellipse([cx-s*.30,cy-s*.05,cx+s*.30,cy+s*.34],fill=(240,196,190))
        for dx in [-1,1]:
            d.arc([cx+dx*s*.30-s*.34,cy-s*.78,cx+dx*s*.30+s*.34,cy-s*.20],180 if dx<0 else 270,270 if dx<0 else 360,fill=(230,214,180),width=max(4,int(s*.09)))
            d.ellipse([cx+dx*s*.52-s*.16,cy-s*.48,cx+dx*s*.52+s*.16,cy-s*.24],fill=(240,220,205))
            d.ellipse([cx+dx*s*.18-s*.07,cy-s*.40,cx+dx*s*.18+s*.07,cy-s*.24],fill=(50,40,40))
            d.ellipse([cx+dx*s*.14-s*.045,cy+s*.12,cx+dx*s*.14+s*.045,cy+s*.22],fill=(190,120,120))
        d.polygon(star_pts(cx-s*.78,cy+s*.72,s*.18),fill=accent)
    elif kind == "clueboard":
        rrs(d,[cx-s*.95,cy-s*.85,cx+s*.95,cy+s*.85],s*.06,fill=(196,150,104),outline=(130,92,58),width=max(4,int(s*.06)))
        cards=[(-.58,-.42,(250,246,235)),(.05,-.50,(255,236,200)),(.62,-.38,(235,245,255)),(-.35,.38,(255,240,240)),(.42,.42,(240,255,240))]
        pts=[]
        for dx,dy,col in cards:
            rrs(d,[cx+dx*s-s*.26,cy+dy*s-s*.30,cx+dx*s+s*.26,cy+dy*s+s*.30],s*.04,fill=col,outline=(120,110,100),width=max(2,int(s*.025)))
            for i in range(3):
                yy=cy+dy*s-s*.12+i*s*.14
                d.line([(cx+dx*s-s*.17,yy),(cx+dx*s+s*.17,yy)],fill=(150,150,160),width=max(2,int(s*.03)))
            d.ellipse([cx+dx*s-s*.07,cy+dy*s-s*.37,cx+dx*s+s*.07,cy+dy*s-s*.23],fill=(215,55,55))
            pts.append((cx+dx*s,cy+dy*s-s*.30))
        for i in range(len(pts)-1):
            d.line([pts[i],pts[i+1]],fill=(215,55,55),width=max(3,int(s*.04)))
        d.line([pts[4],pts[0]],fill=(215,55,55),width=max(3,int(s*.04)))
        d.ellipse([cx+s*.30,cy+s*.48,cx+s*.86,cy+s*1.04],outline=(70,60,90),width=max(5,int(s*.09)))
        d.line([(cx+s*.78,cy+s*.96),(cx+s*1.02,cy+s*1.20)],fill=(70,60,90),width=max(6,int(s*.12)))
    elif kind == "manorkey":
        d.polygon([(cx-s*.80,cy-s*.35),(cx,cy-s*1.05),(cx+s*.80,cy-s*.35)],fill=(70,54,96))
        rrs(d,[cx-s*.68,cy-s*.35,cx+s*.68,cy+s*1.0],s*.05,fill=(96,76,124),outline=(60,46,86),width=max(3,int(s*.04)))
        for dx in [-.38,.38]:
            rrs(d,[cx+dx*s-s*.17,cy-s*.12,cx+dx*s+s*.17,cy+s*.30],s*.04,fill=(255,224,150),outline=(60,46,86),width=max(3,int(s*.035)))
            d.line([(cx+dx*s,cy-s*.12),(cx+dx*s,cy+s*.30)],fill=(60,46,86),width=max(2,int(s*.03)))
        rrs(d,[cx-s*.20,cy+s*.42,cx+s*.20,cy+s*1.0],s*.16,fill=(52,38,76),outline=accent,width=max(3,int(s*.04)))
        d.ellipse([cx+s*.05,cy+s*.66,cx+s*.15,cy+s*.76],fill=accent)
        # big key
        d.ellipse([cx+s*.42,cy+s*.30,cx+s*.92,cy+s*.80],outline=accent,width=max(5,int(s*.11)))
        d.line([(cx+s*.55,cy+s*.68),(cx+s*.02,cy+s*1.12)],fill=accent,width=max(5,int(s*.11)))
        d.line([(cx+s*.16,cy+s*.98),(cx+s*.30,cy+s*1.12)],fill=accent,width=max(4,int(s*.09)))
        d.line([(cx+s*.28,cy+s*.88),(cx+s*.44,cy+s*1.0)],fill=accent,width=max(4,int(s*.09)))
    elif kind == "flashlight":
        for i in range(5):
            a=0.45-i*0.22
            d.polygon([(cx-s*.55,cy+s*.42),(cx+s*1.05,cy-s*.85+i*s*.34),(cx+s*1.05,cy-s*.55+i*s*.34)],fill=(255,240,180))
        d.polygon([(cx-s*.62,cy+s*.28),(cx-s*.30,cy+s*.62),(cx+s*.72,cy-s*.55),(cx+s*.40,cy-s*.90)],fill=(70,76,100))
        d.polygon([(cx+s*.40,cy-s*.90),(cx+s*.72,cy-s*.55),(cx+s*.86,cy-s*.72),(cx+s*.56,cy-s*1.05)],fill=(100,108,135))
        d.line([(cx-s*.55,cy+s*.55),(cx-s*.95,cy+s*.95)],fill=(50,54,76),width=max(6,int(s*.16)))
        # ghost
        gx,gy=cx+s*.52,cy+s*.48
        d.pieslice([gx-s*.34,gy-s*.52,gx+s*.34,gy+s*.16],180,360,fill=(240,246,255))
        d.rectangle([gx-s*.34,gy-s*.18,gx+s*.34,gy+s*.42],fill=(240,246,255))
        for i in range(3):
            x0=gx-s*.34+i*s*.23
            d.polygon([(x0,gy+s*.42),(x0+s*.12,gy+s*.62),(x0+s*.23,gy+s*.42)],fill=(240,246,255))
        for dx in [-.14,.14]:
            d.ellipse([gx+dx*s-s*.06,gy-s*.30,gx+dx*s+s*.06,gy-s*.12],fill=(40,44,80))
        d.ellipse([gx-s*.07,gy-s*.02,gx+s*.07,gy+s*.16],fill=(40,44,80))
    elif kind == "zombieplant":
        for i in range(5):
            x=cx-s*.95+i*s*.48
            d.rectangle([x,cy+s*.35,x+s*.10,cy+s*1.0],fill=(140,100,64))
        d.rectangle([cx-s*1.0,cy+s*.52,cx+s*1.0,cy+s*.64],fill=(160,116,74))
        # pea plant
        d.line([(cx-s*.45,cy+s*.85),(cx-s*.45,cy+s*.05)],fill=(70,160,80),width=max(5,int(s*.12)))
        d.ellipse([cx-s*.82,cy-s*.55,cx-s*.10,cy+s*.17],fill=(110,205,105))
        d.ellipse([cx-s*.30,cy-s*.34,cx+s*.22,cy-s*.02],fill=(110,205,105))
        d.ellipse([cx+s*.10,cy-s*.30,cx+s*.26,cy-s*.06],fill=(60,120,60))
        for dx,dy in [(-.62,-.62),(-.30,-.78)]:
            d.ellipse([cx+dx*s-s*.16,cy+dy*s-s*.10,cx+dx*s+s*.16,cy+dy*s+s*.10],fill=(90,185,95))
        d.ellipse([cx-s*.62,cy-s*.42,cx-s*.48,cy-s*.28],fill=(40,60,40))
        # cartoon zombie head
        zx,zy=cx+s*.58,cy-s*.28
        d.ellipse([zx-s*.34,zy-s*.40,zx+s*.34,zy+s*.28],fill=(165,205,150))
        for dx in [-.15,.15]:
            d.ellipse([zx+dx*s-s*.09,zy-s*.20,zx+dx*s+s*.09,zy-s*.02],fill=(250,250,240))
            d.ellipse([zx+dx*s-s*.035,zy-s*.14,zx+dx*s+s*.035,zy-s*.05],fill=(50,60,50))
        rrs(d,[zx-s*.18,zy+s*.08,zx+s*.18,zy+s*.24],s*.03,fill=(90,70,60))
        for i in range(3):
            d.rectangle([zx-s*.15+i*s*.11,zy+s*.08,zx-s*.06+i*s*.11,zy+s*.17],fill=(250,248,235))
        d.line([(zx-s*.30,zy+s*.28),(zx-s*.55,cy+s*.85)],fill=(120,170,115),width=max(5,int(s*.12)))
        d.line([(zx+s*.30,zy+s*.28),(zx+s*.52,cy+s*.85)],fill=(120,170,115),width=max(5,int(s*.12)))
    elif kind == "saucershield":
        d.arc([cx-s*1.0,cy-s*.55,cx+s*1.0,cy+s*1.25],180,360,fill=accent2,width=max(6,int(s*.12)))
        d.arc([cx-s*.82,cy-s*.40,cx+s*.82,cy+s*1.05],180,360,fill=(170,240,255),width=max(3,int(s*.05)))
        for dx,dy,sc in [(-.62,-.78,.55),(.55,-.92,.70),(0,-.55,.42)]:
            d.ellipse([cx+dx*s-sc*s*.55,cy+dy*s-sc*s*.16,cx+dx*s+sc*s*.55,cy+dy*s+sc*s*.16],fill=(180,190,215))
            d.pieslice([cx+dx*s-sc*s*.30,cy+dy*s-sc*s*.42,cx+dx*s+sc*s*.30,cy+dy*s+sc*s*.10],180,360,fill=(150,235,225))
            for i in range(3):
                lx=cx+dx*s+(i-1)*sc*s*.34
                d.ellipse([lx-sc*s*.07,cy+dy*s+sc*s*.05,lx+sc*s*.07,cy+dy*s+sc*s*.19],fill=accent)
        d.line([(cx+s*.55,cy-s*.80),(cx+s*.30,cy-s*.18)],fill=(255,120,120),width=max(4,int(s*.07)))
        d.line([(cx+s*.30,cy-s*.18),(cx+s*.78,cy-s*.62)],fill=(255,180,120),width=max(4,int(s*.07)))
        for dx,hgt in [(-.62,.42),(-.30,.62),(0,.50),(.30,.70),(.62,.44)]:
            rrs(d,[cx+dx*s-s*.13,cy+s*1.02-hgt*s,cx+dx*s+s*.13,cy+s*1.02],s*.03,fill=(52,62,110),outline=(120,150,220),width=max(2,int(s*.025)))
            for wy in [.18,.36,.54]:
                if wy<hgt:
                    d.rectangle([cx+dx*s-s*.06,cy+s*1.02-wy*s,cx+dx*s+s*.06,cy+s*1.02-wy*s+s*.07],fill=(255,232,160))

    elif kind == "pearldiver":
        d.arc([cx-s*1.05,cy-s*.95,cx+s*1.05,cy+s*.35],0,180,fill=accent2,width=max(4,int(s*.07)))
        for dx,dy,r in [(-.7,-.55,.14),(-.35,-.85,.10),(.55,-.75,.12),(.85,-.35,.09)]:
            d.ellipse([cx+dx*s-r*s,cy+dy*s-r*s,cx+dx*s+r*s,cy+dy*s+r*s],outline=(210,245,255),width=max(2,int(s*.035)))
        d.pieslice([cx-s*.85,cy-s*.15,cx+s*.85,cy+s*1.0],0,180,fill=(245,220,190))
        d.pieslice([cx-s*.68,cy+s*.02,cx+s*.68,cy+s*.85],0,180,fill=(255,238,215))
        d.ellipse([cx-s*.34,cy+s*.28,cx+s*.34,cy+s*.96],fill=(255,252,245),outline=accent,width=max(3,int(s*.05)))
        d.ellipse([cx-s*.18,cy+s*.42,cx+s*.02,cy+s*.62],fill=(255,255,255))
        d.polygon(star_pts(cx+s*.72,cy+s*.55,s*.22),fill=accent)
        d.polygon(star_pts(cx-s*.78,cy+s*.62,s*.16),fill=accent2)
    elif kind == "clawcrane":
        d.line([(cx,cy-s*1.1),(cx,cy-s*.35)],fill=(200,205,220),width=max(4,int(s*.07)))
        d.ellipse([cx-s*.22,cy-s*.55,cx+s*.22,cy-s*.15],fill=(120,128,150))
        for sgn in (-1,1):
            d.line([(cx+sgn*s*.12,cy-s*.28),(cx+sgn*s*.62,cy+s*.28),(cx+sgn*s*.34,cy+s*.62)],fill=(200,205,220),width=max(5,int(s*.09)),joint="curve")
        d.ellipse([cx-s*.52,cy+s*.18,cx+s*.52,cy+s*.92],fill=(240,110,80))
        for sgn in (-1,1):
            d.ellipse([cx+sgn*s*.78-s*.26,cy+s*.05,cx+sgn*s*.78+s*.26,cy+s*.55],fill=(245,130,95))
            d.line([(cx+sgn*s*.30,cy+s*.25),(cx+sgn*s*.42,cy-s*.05)],fill=(240,110,80),width=max(4,int(s*.07)))
            d.ellipse([cx+sgn*s*.42-s*.11,cy-s*.22,cx+sgn*s*.42+s*.11,cy-s*.0],fill=(255,255,255))
            d.ellipse([cx+sgn*s*.42-s*.05,cy-s*.16,cx+sgn*s*.42+s*.05,cy-s*.06],fill=(30,30,40))
        d.arc([cx-s*.25,cy+s*.38,cx+s*.25,cy+s*.78],15,165,fill=(120,40,30),width=max(3,int(s*.05)))
        for dx,col in [(-.85,accent2),(.85,accent),(0,(255,150,200))]:
            d.ellipse([cx+dx*s-s*.20,cy+s*.82,cx+dx*s+s*.20,cy+s*1.18],fill=col)
    elif kind == "ringtoss":
        for dx,hgt,col in [(-.62,.55,(90,180,220)),(0,.95,(240,110,90)),(.62,.55,(120,220,160))]:
            rrs(d,[cx+dx*s-s*.20,cy+s*.95-hgt*s,cx+dx*s+s*.20,cy+s*.95],s*.06,fill=col)
            rrs(d,[cx+dx*s-s*.09,cy+s*.95-(hgt+.38)*s,cx+dx*s+s*.09,cy+s*.95-hgt*s+s*.06],s*.03,fill=col)
            d.ellipse([cx+dx*s-s*.12,cy+s*.95-(hgt+.48)*s,cx+dx*s+s*.12,cy+s*.95-(hgt+.30)*s],fill=(255,240,200))
        d.ellipse([cx-s*.42,cy-s*.95,cx+s*.42,cy-s*.42],outline=accent,width=max(6,int(s*.13)))
        d.ellipse([cx-s*.95,cy-s*.35,cx-s*.45,cy+s*.05],outline=accent2,width=max(5,int(s*.10)))
        d.ellipse([cx+s*.48,cy-s*.55,cx+s*.98,cy-s*.15],outline=(255,150,200),width=max(5,int(s*.10)))
        rrs(d,[cx-s*1.0,cy+s*.95,cx+s*1.0,cy+s*1.12],s*.04,fill=(150,96,52))
    elif kind == "duckpond":
        d.ellipse([cx-s*1.05,cy+s*.35,cx+s*1.05,cy+s*1.05],fill=(70,170,205))
        d.ellipse([cx-s*.85,cy+s*.48,cx+s*.85,cy+s*.92],fill=(110,205,230))
        d.ellipse([cx-s*.62,cy-s*.05,cx+s*.55,cy+s*.72],fill=(255,214,80))
        d.ellipse([cx+s*.18,cy-s*.62,cx+s*.88,cy+s*.08],fill=(255,224,105))
        d.polygon([(cx+s*.80,cy-s*.34),(cx+s*1.12,cy-s*.20),(cx+s*.80,cy-s*.06)],fill=(245,140,60))
        d.ellipse([cx+s*.48,cy-s*.46,cx+s*.66,cy-s*.28],fill=(40,40,50))
        d.arc([cx-s*.45,cy+s*.05,cx+s*.25,cy+s*.62],200,340,fill=(230,180,50),width=max(4,int(s*.07)))
        d.line([(cx-s*.15,cy-s*.72),(cx-s*.15,cy-s*1.12)],fill=(200,205,220),width=max(4,int(s*.06)))
        d.arc([cx-s*.38,cy-s*.95,cx+s*.08,cy-s*.48],180,360,fill=(200,205,220),width=max(4,int(s*.06)))
        d.polygon(star_pts(cx-s*.72,cy-s*.62,s*.18),fill=accent)
    elif kind == "balloondart":
        cols=[(245,100,120),(110,200,245),(150,230,140),(255,205,90),(200,150,255)]
        pos=[(-.62,-.55),(0,-.72),(.62,-.55),(-.35,.05),(.35,.05)]
        for (dx,dy),col in zip(pos,cols):
            d.ellipse([cx+dx*s-s*.34,cy+dy*s-s*.40,cx+dx*s+s*.34,cy+dy*s+s*.40],fill=col)
            d.ellipse([cx+dx*s-s*.20,cy+dy*s-s*.28,cx+dx*s-s*.02,cy+dy*s-s*.02],fill=lerp_c(col,(255,255,255),.45))
            d.polygon([(cx+dx*s-s*.07,cy+dy*s+s*.38),(cx+dx*s+s*.07,cy+dy*s+s*.38),(cx+dx*s,cy+dy*s+s*.52)],fill=lerp_c(col,(0,0,0),.2))
        d.line([(cx-s*.75,cy+s*1.0),(cx-s*.08,cy+s*.18)],fill=(230,230,240),width=max(4,int(s*.06)))
        d.polygon([(cx-s*.95,cy+s*.82),(cx-s*.62,cy+s*.92),(cx-s*.80,cy+s*1.12)],fill=accent)
        d.polygon([(cx-s*.72,cy+s*1.12),(cx-s*.60,cy+s*.90),(cx-s*.44,cy+s*1.05)],fill=(245,100,120))
        d.polygon(star_pts(cx+s*.72,cy+s*.72,s*.20),fill=accent)
    elif kind == "strongman":
        rrs(d,[cx-s*.14,cy-s*1.05,cx+s*.14,cy+s*.85],s*.04,fill=(150,96,52))
        for i in range(5):
            yy=cy+s*.70-i*s*.36
            d.line([(cx-s*.30,yy),(cx+s*.30,yy)],fill=accent if i<4 else (255,90,80),width=max(3,int(s*.05)))
        d.ellipse([cx-s*.30,cy-s*1.32,cx+s*.30,cy-s*.78],fill=(255,205,80),outline=accent,width=max(3,int(s*.05)))
        d.polygon(star_pts(cx,cy-s*1.05,s*.17),fill=(200,80,50))
        rrs(d,[cx-s*.55,cy+s*.85,cx+s*.55,cy+s*1.08],s*.05,fill=(110,68,36))
        d.line([(cx+s*.62,cy+s*.55),(cx+s*.95,cy-s*.05)],fill=(120,80,45),width=max(6,int(s*.10)))
        rrs(d,[cx+s*.72,cy-s*.38,cx+s*1.18,cy+s*.02],s*.06,fill=(90,96,115))
        d.ellipse([cx-s*.85,cy+s*.55,cx-s*.35,cy+s*1.05],fill=(245,130,95))
    elif kind == "fortunecards":
        for dx,dy,col,sym in [(-.58,-.18,(90,60,150),"moon"),(0,-.42,(120,80,180),"sun"),(.58,-.18,(70,50,130),"star")]:
            rrs(d,[cx+dx*s-s*.34,cy+dy*s-s*.52,cx+dx*s+s*.34,cy+dy*s+s*.52],s*.08,fill=col,outline=accent,width=max(3,int(s*.045)))
            if sym=="sun":
                d.ellipse([cx+dx*s-s*.16,cy+dy*s-s*.16,cx+dx*s+s*.16,cy+dy*s+s*.16],fill=(255,214,90))
                for a in range(8):
                    ang=a*_m.pi/4
                    d.line([(cx+dx*s+_m.cos(ang)*s*.22,cy+dy*s+_m.sin(ang)*s*.22),(cx+dx*s+_m.cos(ang)*s*.30,cy+dy*s+_m.sin(ang)*s*.30)],fill=(255,214,90),width=max(3,int(s*.045)))
            elif sym=="moon":
                d.pieslice([cx+dx*s-s*.20,cy+dy*s-s*.24,cx+dx*s+s*.20,cy+dy*s+s*.24],90,270,fill=(240,235,255))
                d.pieslice([cx+dx*s-s*.06,cy+dy*s-s*.24,cx+dx*s+s*.30,cy+dy*s+s*.24],90,270,fill=col)
            else:
                d.polygon(star_pts(cx+dx*s,cy+dy*s,s*.24),fill=accent2)
        d.ellipse([cx-s*.34,cy+s*.42,cx+s*.34,cy+s*1.02],fill=(170,200,255),outline=accent2,width=max(3,int(s*.045)))
        d.ellipse([cx-s*.20,cy+s*.52,cx-s*.02,cy+s*.70],fill=(235,245,255))
        rrs(d,[cx-s*.42,cy+s*.98,cx+s*.42,cy+s*1.14],s*.04,fill=(150,110,60))
    elif kind == "lockpick":
        rrs(d,[cx-s*.92,cy-s*.28,cx+s*.92,cy+s*.95],s*.10,fill=(150,96,52),outline=(110,68,36),width=max(4,int(s*.06)))
        d.arc([cx-s*.92,cy-s*.85,cx+s*.92,cy+s*.30],180,360,fill=(170,112,62),width=max(8,int(s*.16)))
        for dx in (-.55,0,.55):
            d.line([(cx+dx*s,cy-s*.28),(cx+dx*s,cy+s*.95)],fill=(110,68,36),width=max(4,int(s*.06)))
        d.ellipse([cx-s*.30,cy-s*.02,cx+s*.30,cy+s*.58],fill=(255,205,80),outline=accent,width=max(3,int(s*.05)))
        d.ellipse([cx-s*.09,cy+s*.12,cx+s*.09,cy+s*.32],fill=(70,48,24))
        d.polygon([(cx-s*.06,cy+s*.26),(cx+s*.06,cy+s*.26),(cx+s*.10,cy+s*.50),(cx-s*.10,cy+s*.50)],fill=(70,48,24))
        d.line([(cx+s*.28,cy-s*.55),(cx+s*.85,cy-s*1.05)],fill=(220,225,235),width=max(4,int(s*.06)))
        d.line([(cx+s*.85,cy-s*1.05),(cx+s*1.02,cy-s*.88)],fill=(220,225,235),width=max(4,int(s*.06)))
        d.polygon(star_pts(cx-s*.68,cy-s*.72,s*.17),fill=accent)
    elif kind == "alarmgrid":
        for r in range(4):
            for c in range(4):
                x=cx-s*.88+c*s*.46
                y=cy-s*.88+r*s*.46
                on=(r,c) in [(0,0),(1,0),(1,1),(2,1),(2,2),(3,2),(3,3)]
                col=(110,230,160) if on else (52,60,100)
                rrs(d,[x,y,x+s*.40,y+s*.40],s*.05,fill=col,outline=(150,170,230),width=max(2,int(s*.03)))
        d.polygon([(cx+s*.55,cy-s*1.15),(cx+s*.95,cy-s*.80),(cx+s*.75,cy-s*.42),(cx+s*.35,cy-s*.80)],fill=(120,220,255),outline=accent,width=max(3,int(s*.04)))
        d.line([(cx+s*.35,cy-s*.80),(cx+s*.95,cy-s*.80)],fill=(235,250,255),width=max(3,int(s*.04)))
        d.ellipse([cx-s*1.02,cy+s*.72,cx-s*.72,cy+s*1.02],fill=(255,90,80))
        d.ellipse([cx-s*.95,cy+s*.79,cx-s*.85,cy+s*.89],fill=(255,220,210))
    elif kind == "fireworks":
        for dx,dy,r,col in [(-.55,-.55,.52,(255,150,200)),(.45,-.70,.62,accent),(.05,-.05,.45,accent2),(-.75,.25,.34,(150,240,190)),(.80,.15,.36,(160,200,255))]:
            for a in range(12):
                ang=a*_m.pi/6
                d.line([(cx+dx*s+_m.cos(ang)*r*s*.25,cy+dy*s+_m.sin(ang)*r*s*.25),(cx+dx*s+_m.cos(ang)*r*s,cy+dy*s+_m.sin(ang)*r*s)],fill=col,width=max(3,int(s*.045)))
                ex=cx+dx*s+_m.cos(ang)*r*s
                ey=cy+dy*s+_m.sin(ang)*r*s
                d.ellipse([ex-s*.045,ey-s*.045,ex+s*.045,ey+s*.045],fill=(255,255,255))
            d.ellipse([cx+dx*s-s*.07,cy+dy*s-s*.07,cx+dx*s+s*.07,cy+dy*s+s*.07],fill=(255,255,255))
        for dx in (-.6,0,.6):
            d.line([(cx+dx*s,cy+s*1.05),(cx+dx*s,cy+s*.55)],fill=(255,220,160),width=max(3,int(s*.04)))
            d.polygon(star_pts(cx+dx*s,cy+s*.45,s*.10),fill=accent)
        rrs(d,[cx-s*1.05,cy+s*1.02,cx+s*1.05,cy+s*1.16],s*.04,fill=(40,48,96))
    else:
        d.polygon(star_pts(cx, cy, s), fill=accent)

def make_icon(spec, path, size=512):
    img = gradient(size, size, spec["bg_top"], spec["bg_bottom"])
    glow(img, size / 2, size / 2, size * .42, spec["accent"], 70)
    d = ImageDraw.Draw(img)
    rng = random.Random(spec["slug"])
    speckles(d, size, size, rng, 60)
    d.ellipse([size * .07, size * .07, size * .93, size * .93], outline=lerp_c(spec["accent"], (255, 255, 255), .3), width=6)
    motif(d, spec["motif"], size / 2, size / 2, size * .30, spec["accent"], spec["accent2"])
    img.save(path)
    return img

def make_adaptive(spec, fg_path, bg_path, size=432):
    bg = gradient(size, size, spec["bg_top"], spec["bg_bottom"])
    glow(bg, size / 2, size / 2, size * .45, spec["accent"], 60)
    bg.save(bg_path)
    fg = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(fg)
    motif(d, spec["motif"], size / 2, size / 2, size * .26, spec["accent"], spec["accent2"])
    fg.save(fg_path)

def wrap(d, text, f, max_w):
    words, lines, cur = text.split(), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if d.textlength(t, font=f) <= max_w or not cur:
            cur = t
        else:
            lines.append(cur); cur = w
    if cur: lines.append(cur)
    return lines

def make_banner(spec, path):
    w, h = 1024, 500
    img = gradient(w, h, spec["bg_top"], spec["bg_bottom"])
    glow(img, 250, 250, 230, spec["accent"], 80)
    d = ImageDraw.Draw(img)
    speckles(d, w, h, random.Random(spec["slug"] + "b"), 110)
    motif(d, spec["motif"], 250, 255, 140, spec["accent"], spec["accent2"])
    f = font(84)
    lines = wrap(d, spec["title"].upper(), f, 540)
    y = 250 - len(lines) * 48
    for ln in lines:
        d.text((470, y), ln, font=f, fill=(255, 255, 255)); y += 96
    d.text((474, y + 6), spec["tagline"], font=font(34, bold=False), fill=spec["accent2"])
    d.text((474, h - 52), "MR SAQLAIN PRODUCTIONS", font=font(24), fill=(255, 255, 255))
    img.save(path)

CAPTIONS = ["{tagline}", "{mechanic_short}", "No ads. No interruptions. Just play.", "Best score saved - play anywhere, offline"]

def make_screenshots(spec, outdir):
    portrait = spec["orientation"] == "portrait"
    w, h = (1080, 1920) if portrait else (1920, 1080)
    mech_short = spec["mechanic"].split(",")[0]
    caps = [c.format(tagline=spec["tagline"], mechanic_short=mech_short) for c in CAPTIONS]
    paths = []
    for i in range(4):
        img = gradient(w, h, spec["bg_top"], spec["bg_bottom"])
        rng = random.Random(spec["slug"] + str(i))
        glow(img, w / 2, h * .42, min(w, h) * .5, spec["accent"], 55)
        d = ImageDraw.Draw(img)
        speckles(d, w, h, rng, 140)
        # HUD mock
        d.rectangle([0, 0, w, 120], fill=(0, 0, 0))
        d.text((36, 60), "SCORE %d" % (1250 * (i + 1)), font=font(52), fill=(255, 255, 255), anchor="lm")
        d.rounded_rectangle([w - 130, 22, w - 36, 98], 18, fill=(70, 70, 84))
        d.text((w - 83, 60), "II", font=font(46), fill=(255, 255, 255), anchor="mm")
        # scene elements
        for k in range(7):
            x = rng.uniform(w * .12, w * .88); y = rng.uniform(h * .2, h * .68)
            s = rng.uniform(46, 96)
            if k == 0:
                motif(d, spec["motif"], w / 2, h * .42, min(w, h) * .20, spec["accent"], spec["accent2"])
            else:
                motif(d, spec["motif"], x, y, s * .55, lerp_c(spec["accent"], (0, 0, 0), .15), spec["accent2"])
        # caption band
        band_y = h - (340 if portrait else 250)
        d.rectangle([0, band_y, w, h], fill=(8, 8, 16))
        d.rectangle([0, band_y, w, band_y + 8], fill=spec["accent"])
        f = font(58 if portrait else 54)
        lines = wrap(d, caps[i], f, w - 140)
        y = band_y + (86 if portrait else 64)
        for ln in lines[:3]:
            d.text((w / 2, y), ln, font=f, fill=(255, 255, 255), anchor="mm"); y += 72
        d.text((w / 2, h - 44), spec["title"].upper() + "  -  MR SAQLAIN PRODUCTIONS",
               font=font(30), fill=spec["accent2"], anchor="mm")
        p = os.path.join(outdir, "screenshot_%d.png" % (i + 1))
        img.save(p); paths.append(p)
    return paths

# ---------------- audio ----------------
SR = 22050
def write_wav(path, samples):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1); wf.setsampwidth(2); wf.setframerate(SR)
        frames = b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in samples)
        wf.writeframes(frames)

def tone(freq, dur, vol=0.5, slide=1.0, wave_kind="sine", attack=0.01):
    n = int(SR * dur); out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = freq * (1 + (slide - 1) * i / n)
        phase += 2 * math.pi * f / SR
        if wave_kind == "sine": v = math.sin(phase)
        elif wave_kind == "tri": v = 2 * abs(2 * (phase / (2 * math.pi) % 1) - 1) - 1
        elif wave_kind == "square": v = 0.6 if math.sin(phase) >= 0 else -0.6
        else: v = math.sin(phase) + 0.3 * math.sin(2 * phase)
        env = min(1.0, t / attack) * math.exp(-2.2 * t / dur)
        out.append(v * vol * env)
    return out

def noise(dur, vol=0.4, rng=None):
    rng = rng or random.Random(7)
    n = int(SR * dur); out = []; last = 0.0
    for i in range(n):
        last = last * 0.72 + rng.uniform(-1, 1) * 0.28
        out.append(last * vol * math.exp(-3.0 * i / n))
    return out

def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = [0.0] * n
    for t in tracks:
        for i, v in enumerate(t):
            out[i] += v
    peak = max(0.001, max(abs(v) for v in out))
    if peak > 0.92:
        out = [v * 0.92 / peak for v in out]
    return out

def seq(notes, root, step=0.11, vol=0.42, kind="sine"):
    out = []
    for semi in notes:
        f = root * (2 ** (semi / 12))
        seg = tone(f, step * 1.7, vol, wave_kind=kind)
        need = int(SR * step)
        out.extend(seg[:need] if len(seg) >= need else seg + [0.0] * (need - len(seg)))
    out.extend(tone(root * (2 ** (notes[-1] / 12)), 0.35, vol, wave_kind=kind))
    return out

def make_audio(spec, outdir):
    os.makedirs(outdir, exist_ok=True)
    root = spec["root"]; rng = random.Random(spec["slug"])
    kinds = ["sine", "tri", "soft", "square"]
    kind = kinds[spec["n"] % 4]
    sfx = {
        "ui": tone(root * 2, 0.09, 0.35, slide=1.25, wave_kind=kind),
        "tap": tone(root * 1.5, 0.07, 0.4, slide=0.8, wave_kind=kind),
        "pop": tone(root * 2.4, 0.12, 0.5, slide=0.45, wave_kind="sine"),
        "coin": seq([12, 19], root, 0.07, 0.4, kind),
        "good": seq([0, 4, 7], root, 0.09, 0.42, kind),
        "bad": tone(root * 0.75, 0.28, 0.42, slide=0.7, wave_kind="square"),
        "hit": mix(noise(0.16, 0.5, rng), tone(root * 0.5, 0.18, 0.5, slide=0.6)),
        "hurt": tone(root * 1.2, 0.3, 0.45, slide=0.55, wave_kind="square"),
        "jump": tone(root, 0.22, 0.4, slide=2.0, wave_kind=kind),
        "power": seq([0, 7, 12, 16], root, 0.08, 0.42, kind),
        "win": seq([0, 4, 7, 12, 16, 19, 24], root, 0.12, 0.45, kind),
        "lose": seq([7, 4, 0, -5], root, 0.16, 0.42, kind),
    }
    for name, samples in sfx.items():
        write_wav(os.path.join(outdir, name + ".wav"), samples)
    # music: 8-bar loop, chord pads + pentatonic melody, per-game root/tempo
    beat = 60.0 / spec["tempo"]
    bar = beat * 4
    total = bar * 8
    n = int(SR * total)
    track = [0.0] * n
    chords = [[0, 4, 7], [-3, 0, 4], [5, 9, 12], [7, 11, 14]]  # I vi IV V-ish
    penta = [0, 2, 4, 7, 9, 12, 14, 16]
    mrng = random.Random(spec["slug"] + "music")
    for b in range(8):
        chord = chords[b % 4]
        start = int(b * bar * SR)
        for semi in chord:
            seg = tone(root * 0.5 * (2 ** (semi / 12)), bar, 0.13, wave_kind="soft", attack=0.25)
            for i, v in enumerate(seg):
                if start + i < n: track[start + i] += v
        # bass on beats 1 and 3
        for bt in (0, 2):
            seg = tone(root * 0.25 * (2 ** (chord[0] / 12)), beat * 0.9, 0.30, wave_kind="sine")
            s0 = start + int(bt * beat * SR)
            for i, v in enumerate(seg):
                if s0 + i < n: track[s0 + i] += v
        # melody eighth notes
        for e in range(8):
            if mrng.random() < 0.22: continue
            semi = penta[mrng.randrange(len(penta))] + (12 if mrng.random() < 0.3 else 0)
            seg = tone(root * (2 ** (semi / 12)), beat * 0.62, 0.20, wave_kind=kind)
            s0 = start + int(e * beat * 0.5 * SR)
            for i, v in enumerate(seg):
                if s0 + i < n: track[s0 + i] += v
    peak = max(abs(v) for v in track) or 1
    track = [v * 0.8 / peak for v in track]
    # tiny fade at loop seam
    fade = int(SR * 0.02)
    for i in range(fade):
        track[i] *= i / fade
        track[-1 - i] *= i / fade
    write_wav(os.path.join(outdir, "music.wav"), track)
