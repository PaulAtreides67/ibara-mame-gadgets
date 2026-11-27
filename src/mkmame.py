"""mkmame.py <out dir> <artwork dir> <font8.png> [--blklogo= --bond= --blkships=]: ibara360's GADGETS as MAME artwork.

User 2026-10-26: "port the ibara and kuro gadgets to make them work on mame (omit the joystick gadget, keep the text
based controls)", "also, make the ibara gadgets work with the ibarao rom", then "no 4:3, tate or co-op gadgets, you
can eliminate those from this mame project": the 16:9 view (gadgets.c's GV_WIDE) for one player only.

Runs tools/card/mkcard.py as it is (into <out dir>/card, its C output unused and deleted) and takes its pictures at
their full size: the 1080p backgrounds (ibara's and Kuro BL's), the 1080p plates (PIECES), the artwork's own digits,
medals, drops and items (Baffo's PNGs as they are), the game's font and Kuro BL's ships (whole pixels, enlarged 8x /
4x so MAME's scaler keeps them sharp), and (test 97) STATUS and WEAPON re-cut to their row counts (ROWS). Writes <out dir>/artwork/<set>/<set>.lay (MAME loads <set>.lay before
default.lay, so Baffo's default.lay may stay in the same folder) with gd_*.png beside it, for ibara (ibarao, its
clone, uses ibara's folder) and ibarablk.

The layout has one view: the background, the game screen and a pool of items of one element (state = gadgets.c's
sprite id, the CS_* order of card_layout.h; WHITE a rect) that tools/mame/gadgets.lua (the layout script: gadgets.c
and bossclock.c in Lua) places, sizes and tints every frame. The sprite sizes it works with are the atlas's (720p,
card_sprites), so its numbers are gadgets.c's.

Run (from the project; mkcard.py's arguments, less --ps2 / --booklet, which only make the 4:3 panels; Baffo's artwork
is work/card/baffo, his ibara.zip unpacked, since the D: artwork folder now holds this output):
  python tools/mame/mkmame.py mame work/card/baffo work/card/art/font8.png
      --blklogo=work/card/blk/logo/kurobl_logo.png "--bond=<IDVDTLI_0009.jpg>" --blkships=work/card/blk/ships
Speed (MAME draws an item per quad, and calls Lua twice for each one in use every frame): the texts gadgets.lua draws
that never change (its string literals at the 2x size, "TYPE A".."TYPE D") are each one picture (LABEL; the glyphs
composited in order, as MAME layers them), and the 40 bomb fragment bars (WEAPON's BOMB row since test 97, STATUS's
before) are one picture per count (FRAG_0..40).
A run draws about 100 items this way (265 glyph by glyph).
"""
import os
import re
import runpy
import shutil
import sys

from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
MKCARD = os.path.join(HERE, '..', 'card', 'mkcard.py')
LUA = open(os.path.join(HERE, 'gadgets.lua'), encoding='utf-8').read()
POOL = 320  # items (gadgets.c: GD_MAX_QUADS 1024): about twice the most a run drew (167 ibara, 149 Kuro BL)
LK = 4      # label and fragment pictures: 4 pixels a design pixel (the glyphs' 8 a font pixel)
W, H = 1280, 720
SCREEN = (370, 0, 540, 720)  # main.c alone_layout(): the 3:4 picture at full height, centred

OUT = sys.argv[1]
ART, FONT = sys.argv[2], sys.argv[3]
CARD_OUT = os.path.join(OUT, 'card')
sys.argv = [MKCARD, ART, FONT, CARD_OUT] + [a for a in sys.argv[4:] if not a.startswith(('--ps2=', '--booklet='))]
print('mkcard.py:', ' '.join(sys.argv[1:]))
G = runpy.run_path(MKCARD, run_name='mkcard')

sprites = G['sprites']                      # (sid, 720p image) in CS_* order
ids = [sid for sid, _ in sprites]
size = {sid: im.size for sid, im in sprites}
PIECES, NAMES, P169 = G['PIECES'], G['NAMES'], G['P169']


def art(name):
    return Image.open(os.path.join(ART, name)).convert('RGBA')


def nearest(im, k):
    return im.resize((im.width * k, im.height * k), Image.Resampling.NEAREST)


def sprite_source(sid):
    """(file key, picture) MAME scales for sprite sid, or None: WHITE is a rect; the sticks and buttons (user: the
    joystick gadget left out), the 4:3 plates and the tate / 4:3 short plates are not drawn on this view"""
    if sid == 'WHITE' or sid.startswith(('STICK_', 'BUTTON_', 'PLATE43_')):
        return None
    if sid.startswith('FONT_'):
        im = nearest(G['glyph'](int(sid[5:], 16)), 8)
        return (sid.lower(), im) if im.getchannel('A').getbbox() else None
    if sid.startswith('DIGIT_'):
        return 'digit_%s' % sid[-1], art('%s.png' % sid[-1])  # L, S and M: one picture at three sizes
    if sid.startswith(('MEDAL_', 'POWERUP_', 'DROP_')):
        return sid.lower(), art(sid.lower() + '.png')
    if sid.startswith('SHIP_'):
        return sid.lower(), nearest(dict(sprites)[sid], 4)
    if sid.startswith('PLATE_'):
        name = sid[6:].lower()
        return ('plate_' + name, PIECES[name][0]) if name in P169 else None
    raise SystemExit('no source for sprite ' + sid)


def lua_str(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'


# the texts gadgets.lua draws whole: its string literals of printable ASCII (2+ characters, no format), less its names
# for MAME and its settings (harmless if kept: a picture never drawn)
def labels():
    out = set('TYPE ' + c for c in 'ABCD')
    for m in re.finditer(r'"([ -~]*?)"', LUA):
        t = m.group(1)
        if len(t) >= 2 and '%' not in t and '\\' not in t and not t.startswith(':') and not re.fullmatch(r'[a-z0-9_]+', t)\
                and 'GADGETS' not in t:
            out.add(t)
    return sorted(out)


LABELS = labels()
LABEL0 = len(ids) + 1           # their states (after the sprites and BLANK)
FRAG0 = LABEL0 + len(LABELS)    # then FRAG_0..FRAG_40
# test 97's plates of any number of rows (gadgets.c spr_rows / plate_rows_at): STATUS (a 4-row sprite) drawn 3 rows
# tall, WEAPON (the 6-row sprite) as tall as its rows (ibara 7, or 8 with RAPID on it; Kuro BL 8). gadgets.c keeps the
# sprite's top 56 and bottom 28 canvas rows and repeats or cuts the plain rows between; here each height is one picture
# made the same way from the 1080p plate (one item, not a quad per slice)
ROWS = (('status', 4, (3,)), ('weapon6', 6, (6, 7, 8, 9)))
ROWS_T, ROWS_B = 56, 28         # canvas rows kept at the top and the bottom (gadgets.c plate_rows_at, 16:9)
ROWS0 = FRAG0 + 41              # then those pictures, in ROWS order
ROWS_LIST = [(name, base, n) for name, base, ns in ROWS for n in ns]


def label_image(t):
    """t at the 2x size (16-pixel glyphs 14 apart), LK pixels a design pixel"""
    g = 16 * LK
    im = Image.new('RGBA', (14 * LK * (len(t) - 1) + g, g), (0, 0, 0, 0))
    for i, ch in enumerate(t):
        if 0x20 < ord(ch) < 0x80:
            im.alpha_composite(G['glyph'](ord(ch)).resize((g, g), Image.Resampling.NEAREST), (14 * LK * i, 0))
    return im


def frag_image(n):
    """STATUS's bomb fragments, n of 40 lit: gadgets.c status_bombs' boxes (3 x 12, 4 apart, 4 more after 20)"""
    im = Image.new('RGBA', (163 * LK, 12 * LK), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for k in range(40):
        x = 4 * k + (4 if k >= 20 else 0)
        d.rectangle((x * LK, 0, (x + 3) * LK - 1, 12 * LK - 1), fill=(242, 199, 38, 255) if k < n else (64, 56, 64, 255))
    return im


def rows_image(name, base, rows):
    """plate name (base rows tall) at rows rows: gadgets.c spr_rows on the 1080p plate"""
    im = PIECES[name][0]
    w720, h720 = G['size720'](name)
    k = G['PLATE_K'].get(name, G['KS'])
    s = im.height / h720                                   # 1080p rows a canvas row
    height = round((h720 + (rows - base) * 20 * k) * s)
    t, b = round(ROWS_T * s), round(ROWS_B * s)
    mid = im.crop((0, t, im.width, im.height - b))
    out = Image.new('RGBA', (im.width, height), (0, 0, 0, 0))
    out.paste(im.crop((0, 0, im.width, t)), (0, 0))
    y = t
    while y < height - b:
        seg = min(mid.height, height - b - y)
        out.paste(mid.crop((0, 0, im.width, seg)), (0, y))
        y += seg
    out.paste(im.crop((0, im.height - b, im.width, im.height)), (0, height - b))
    return out


def lua_tables(game):
    """gadgets.c's tables (card_layout.h, card_art.c) as Lua, 16:9 only"""
    out = ['-- generated by tools/mame/mkmame.py from tools/card/mkcard.py (card_layout.h, card_art.c)',
           'local GAME_ART = %s' % lua_str(game), 'local CS = {']
    for i, sid in enumerate(ids):
        out.append('\t%s = %d,' % (sid, i))
    out.append('}')
    out.append('local CS_BLANK = %d' % len(ids))
    out.append('local LABEL = { -- texts drawn whole (state; mkmame.py labels())')
    for i, t in enumerate(LABELS):
        out.append('\t[%s] = %d,' % (lua_str(t), LABEL0 + i))
    out.append('}')
    out.append('local FRAG0 = %d -- WEAPON\'s bomb fragments (STATUS\'s before test 97), 0..40 lit' % FRAG0)
    out.append('local ROWPIC = { -- test 97: plates drawn n rows tall, by sprite id: [n] = state (mkmame.py ROWS)')
    for name, base, ns in ROWS:
        out.append('\t[CS.PLATE_%s] = {%s},' % (name.upper(), ', '.join(
            '[%d] = %d' % (n, ROWS0 + ROWS_LIST.index((name, base, n))) for n in ns)))
    out.append('}')
    out.append('local SW, SH = {}, {} -- the atlas sizes (720p), by sprite id')
    out.append('do')
    out.append('\tlocal t = {%s}' % ', '.join('%d, %d' % size[sid] for sid in ids))
    out.append('\tfor i = 0, %d do SW[i], SH[i] = t[2 * i + 1], t[2 * i + 2] end' % (len(ids) - 1))
    out.append('end')
    L = {}
    for name in NAMES:
        p, (x, y), w = PIECES[name]
        if w and name in P169:
            L[name] = (x + w[0], y + w[1], x + w[2], y + w[3])
    out.append('local CL = { -- the windows, design pixels (test 63\'s 16:9 places)')
    for k, r in sorted(L.items()):
        x0, y0, x1, y1 = G['r720'](r)
        out.append('\t%s = {x = %d, y = %d, w = %d, h = %d},' % (k.upper(), x0, y0, x1 - x0, y1 - y0))
    out.append('}')
    out.append('local CARD_KS = %.4f' % G['KS'])
    out.append('-- the plates: design origin, scale, sprite, place in the 16:9 canvas')
    out.append('local PLATES = {')
    for name in NAMES:
        if name not in P169:
            continue
        ox, oy = G['design720'](name)
        out.append('\t%s = {ox = %.4f, oy = %.4f, k = %.4f, sprite = CS.PLATE_%s, x = %d, y = %d},' % (
            name.upper(), ox, oy, G['PLATE_K'].get(name, G['KS']), name.upper(), *P169[name]))
    out.append('}')
    return '\n'.join(out) + '\n'


def write_game(game, bg):
    d = os.path.join(OUT, 'artwork', game)
    os.makedirs(d, exist_ok=True)
    for f in os.listdir(d):
        if f.startswith('gd_') and f.endswith('.png'):
            os.remove(os.path.join(d, f))
    bg.convert('RGB').save(os.path.join(d, 'gd_bg.png'), optimize=True)
    files, saved = {}, set()
    for sid in ids:
        src = sprite_source(sid)
        if not src:
            continue
        f = 'gd_%s.png' % src[0]
        if f not in saved:
            src[1].save(os.path.join(d, f), optimize=True)
            saved.add(f)
        files[sid] = f
    lines = ['<?xml version="1.0"?>',
             '<!-- ibara360 GADGETS for MAME (tools/mame/mkmame.py; the layout script is tools/mame/gadgets.lua).',
             '     Built on Baffo\'s MAME artwork for ibara: original art by Cave, designed by Baffo, coding by Olifante.',
             '     Needs MAME 0.230 or later with its layout plugin on (-plugin layout, or "layout 1" in plugin.ini). -->',
             '<mamelayout version="2">',
             '\t<element name="gd_bg"><image file="gd_bg.png" /></element>',
             '\t<element name="gd_warn" defstate="1">',
             '\t\t<text state="1" string="GADGETS: turn on MAME\'s layout plugin (-plugin layout)" />',
             '\t\t<text state="2" string="GADGETS: this set is not supported (ibara, ibarao, ibarablk)" />',
             '\t</element>',
             '\t<element name="gd" defstate="%d">' % len(ids)]
    for i, sid in enumerate(ids):
        if sid == 'WHITE':
            lines.append('\t\t<rect state="%d" />' % i)
        elif sid in files:
            lines.append('\t\t<image state="%d" file="%s" />' % (i, files[sid]))
    for i, t in enumerate(LABELS):
        f = 'gd_label_%03d.png' % i
        label_image(t).save(os.path.join(d, f), optimize=True)
        lines.append('\t\t<image state="%d" file="%s" /><!-- %s -->' % (LABEL0 + i, f, t.replace('--', '-')))
    for n in range(41):
        f = 'gd_frag_%02d.png' % n
        frag_image(n).save(os.path.join(d, f), optimize=True)
        lines.append('\t\t<image state="%d" file="%s" />' % (FRAG0 + n, f))
    for i, (name, base, n) in enumerate(ROWS_LIST):
        f = 'gd_plate_%s_r%d.png' % (name, n)
        rows_image(name, base, n).save(os.path.join(d, f), optimize=True)
        lines.append('\t\t<image state="%d" file="%s" />' % (ROWS0 + i, f))
    saved |= set(range(len(LABELS) + 41 + len(ROWS_LIST)))
    lines += ['\t</element>',
              '\t<view name="GADGETS">',
              '\t\t<bounds x="0" y="0" width="%d" height="%d" />' % (W, H),
              '\t\t<element id="bg" ref="gd_bg"><bounds x="0" y="0" width="%d" height="%d" /></element>' % (W, H),
              '\t\t<screen index="0"><bounds x="%d" y="%d" width="%d" height="%d" /></screen>' % SCREEN]
    for i in range(POOL):
        lines.append('\t\t<element id="q%d" ref="gd"><bounds x="0" y="0" width="1" height="1" /></element>' % i)
    lines += ['\t\t<element id="warn" ref="gd_warn"><bounds x="%d" y="%d" width="%d" height="24" />'
              '<color red="1" green="0.25" blue="0.25" /></element>' % (W // 2 - 300, H - 30, 600),
              '\t</view>']
    script = lua_tables(game) + 'local POOL = %d\n' % POOL + open(os.path.join(HERE, 'gadgets.lua'), encoding='utf-8').read()
    assert ']]>' not in script
    lines += ['\t<script><![CDATA[', script, ']]></script>', '</mamelayout>', '']
    with open(os.path.join(d, game + '.lay'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(lines))
    print('%s: %d pictures + gd_bg.png, %s.lay' % (game, len(saved), game))


write_game('ibara', G['bare'])
if G.get('bgblk720') is not None:
    write_game('ibarablk', G['blk'])
else:
    print('no --blklogo: no Kuro BL artwork')
shutil.rmtree(CARD_OUT, ignore_errors=True)
# MAME 0.289's plugin loader and layout plugin (BSD-3-Clause, from mamedev/mame tag mame0289): layout scripts run only
# through them, and the cv1ke build's folder has neither
shutil.copytree(os.path.join(HERE, 'plugins'), os.path.join(OUT, 'plugins'), dirs_exist_ok=True)
shutil.copy(os.path.join(HERE, 'README.md'), os.path.join(OUT, 'README.md'))
