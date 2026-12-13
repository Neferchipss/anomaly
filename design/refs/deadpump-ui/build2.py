import base64, json, os, re, shutil
from PIL import Image
import kit
from kit import PAD, plate

for n in ['hud', 'clear', 'ending', 'death', 'load_l1', 'load_l2', 'load_l3', 'load_boss', 'now_title', 'now_hud', 'vm_pistol', 'vm_rifle', 'vm_volley', 'side_pistol',
          'satt_rifle', 'satt_volley', 'c_gatt_volley', 'c_gun_rifle', 'p_brute', 'p_jackal_claw', 'i_grapple']:
    if not os.path.exists(f'img/{n}.webp'):
        shutil.copy(f'../img/{n}.webp', f'img/{n}.webp')
kit.weld()
kit.spark()
_n = [0]


def u(v): return f'{v / 19.2:.3f}cqw'
def pimg(w, h, kind, lit, slant, seed, window, cls=''):
    f = plate(w, h, kind, lit, slant, seed, True, window)
    return f'<img class="{cls}" src="{f}" alt="" style="left:{u(-PAD)};top:{u(-PAD)};width:{u(w + 2 * PAD)};height:{u(h + 2 * PAD)}">'
def P(x, y, w, h, kind='cream', inner='', lit=False, rot=0, slant=14, window=None, attrs='', cls='', both=False, right=False, bottom=False, tag='div'):
    """A plate at x, y in 1920x1080 pixels. both: carries an unlit and a lit picture, shown by class .on"""
    _n[0] += 1
    pics = pimg(w, h, kind, False, slant, _n[0], window, 'un') + pimg(w, h, 'dark', True, slant, _n[0], window, 'li') if both else pimg(w, h, kind, lit, slant, _n[0], window)
    return f'<{tag} class="p k-{kind} {cls}{" lit" if lit else ""}" {attrs} style="{"right" if right else "left"}:{u(x)};{"bottom" if bottom else "top"}:{u(y)};width:{u(w)};height:{u(h)};transform:rotate({rot}deg)">{pics}{inner}</{tag}>'
def T(t, size, x=30, cls='st', style=''): return f'<span class="c {cls}" style="left:{u(x)};font-size:{u(size)};{style}">{t}</span>'
def at(x, y, inner, style=''): return f'<div style="left:{u(x)};top:{u(y)};{style}">{inner}</div>'
def scr(img, inner, cls='', attrs='', dim=''):
    b = f'<img class="bg" src="img/{img}.webp" alt="" style="{dim}">' if img else ''
    return f'<div class="s {cls}" {attrs}>{b}{inner}</div>'
def cap(h, p): return f'<div class="cap"><h3>{h}</h3><p>{p}</p></div>'
def btn(x, y, w, h, t, lit=False, kind='cream', size=34, **k): return P(x, y, w, h, 'dark' if lit else kind, T(t, size, 34), lit=lit, **k)
def wall(kind='dark', seed=0):
    f = f'img/wall_{kind}.webp'
    import random
    kit.fill(kind, 1920, 1080, random.Random(seed)).resize((1280, 720)).save(f, quality=80)
    return f'<img class="bg" src="{f}" alt="">'
B = '<div class="shade"></div>'
kinds = ['cream', 'rust', 'steel', 'cream', 'rust']

# ---- title
items = ['Continue', 'New game', 'Level select', 'Upgrades', 'Codex']
ws = [400, 360, 430, 370, 330]
off = [0, 22, 6, 30, 12]
m = ''.join(P(150 + off[i], 352 + i * 92, ws[i], 76, kinds[i], T(t, 42, 40), both=True, rot=[-1, .7, -.5, 1, -1.2][i], tag='button', cls='mi' + (' on' if i == 0 else ''), attrs=f'data-mi') for i, t in enumerate(items))
m += ''.join(P(x, 836, w, 54, 'steel', T(t, 25, 30), both=True, rot=r, slant=9, tag='button', cls='mi', attrs='data-mi') for x, w, t, r in ((150, 166, 'Options', 1), (336, 162, 'Credits', -1), (518, 118, 'Quit', 1.5)))
cables = '<svg class="cab" viewBox="0 0 1920 1080" fill="none" stroke="#141012" stroke-width="7"><path d="M210 210C196 280 214 320 206 372M520 210C540 300 500 330 512 380M214 420c-30 90 30 160-4 260M500 590c30 90-40 130-20 260"/></svg>'
title = scr('title2', B + cables + m + '<div class="note" style="left:7.8cqw;bottom:2.6cqw">Level 2, Junkyard to the Street</div>')

# ---- hud
cells = '<div class="cells">' + '<i></i>' * 4 + '</div>'
hud = scr('hud', '<img class="vm" data-m="pistol" src="img/vm_pistol.webp" alt=""><img class="vm offm" data-m="rifle" src="img/vm_rifle.webp" alt=""><img class="vm offm" data-m="volley" src="img/vm_volley.webp" alt=""><div class="ragefx"></div>'
 + '<div class="xh"><svg viewBox="-50 -50 100 100" fill="none" stroke="#ffecf1" stroke-width="3.4"><g data-x="pistol"><circle r="4" fill="#ffecf1" stroke="none"/></g><g data-x="rifle"><path d="M0-22v12M0 22v-12M-22 0h12M22 0h-12"/><circle r="2" fill="#ffecf1" stroke="none"/></g><g data-x="volley"><path d="M-34-18v-16h16M34-18v-16h-16M-34 18v16h16M34 18v16h-16"/></g></svg></div>'
 + P(52, 70, 344, 112, 'rivet', f'<span class="dg ghost" style="left:{u(40)};top:{u(22)};font-size:{u(84)}">888</span><span class="dg" data-hp style="left:{u(40)};top:{u(22)};font-size:{u(84)};width:{u(152)}">100</span>{cells}', slant=18, window=(32, 18, 280, 76), bottom=True, cls='hp', rot=-1)
 + f'<div class="seam" style="left:{u(58)};bottom:{u(26)};width:{u(330)}"><div class="bead"></div><div class="bead hot" data-rb style="width:42%"></div></div>'
 + P(52, 44, 452, 116, 'rivet', f'<div class="sil"></div><span class="dg" data-am style="right:{u(112)};top:{u(22)};font-size:{u(84)}">12</span><span class="dg sm" data-rs style="left:{u(352)};top:{u(50)};font-size:{u(40)}">∞</span>', slant=18, window=(28, 18, 396, 80), bottom=True, right=True, cls='wp', rot=1)
 + P(330, 178, 190, 48, 'cream', T('<b>E</b> Grapple', 21, 24), slant=8, bottom=True, right=True, rot=1) + P(104, 178, 206, 48, 'rust', T('<b>G</b> Satchel 2', 21, 24), slant=8, bottom=True, right=True, rot=-1)
 + P(56, 46, 168, 62, 'steel', f'<span class="dg" style="left:{u(28)};top:{u(12)};font-size:{u(40)}">5</span>' + T('left', 26, 80), slant=10, window=(18, 11, 46, 40), right=True, cls='leftn', rot=1)
 + P(560, 44, 800, 92, 'rust', T('The Heart of the Wreck', 30, 0, 'st', 'right:0;text-align:center;top:26%') + '<div class="slit"><i></i></div>', cls='boss', window=(44, 54, 712, 18)), 'hud', 'id="hud"')

# ---- loading
LV = {'load_l1': (['Outskirts', 'to the Junkyard'], "Parry the first hit of a Claw's double swipe to stagger it.", 'Jackal Claws running at you across the first arena.'),
      'load_l2': (['Junkyard', 'to the Street'], 'A grapple point rests for two seconds. Chain to a different one.', 'A Pouncer at the top of its leap, with a Scrap Kite circling behind it.'),
      'load_l3': (['Outpost', 'into the Factory'], "A staggered enemy's weak points take extra damage.", 'A Brute swinging its gun across the gate while a Herald calls the pack on.'),
      'load_boss': (['The Heart', 'of the Wreck'], 'Detonate a satchel at your feet to blast jump. It never hurts you.', 'The boss chamber from the door, with the core lit.')}
def seamfull(cls=''): return f'<div class="seam big {cls}"><div class="gap"></div><div class="bead done"></div><div class="bead fresh"></div><img class="sp" src="img/spark.webp" alt=""></div>'
load = scr('load_l1', B + P(76, 690, 640, 112, 'cream', T('', 78, 44, 'st', '') .replace('<span', '<span data-l1', 1), rot=-1.6, slant=20) + P(150, 790, 860, 104, 'rust', T('', 68, 46).replace('<span', '<span data-l2', 1), rot=.8, slant=20)
 + f'<div class="tip" data-lt style="left:{u(96)};top:{u(922)}"></div>' + seamfull(), 'load', 'id="load"')

# ---- level select
def frame(x, y, w, h, img, name, sub, lit=False, locked=False, rot=0):
    win = (26, 26, w - 52, h - 150)
    pic = f'<img src="img/{img}.webp" alt="" style="left:{u(26)};top:{u(26)};width:{u(w - 52)};height:{u(h - 150)};object-fit:cover">'
    if locked:
        pic = P(14, 14, w - 28, h - 128, 'shutter', P(40, h / 2 - 110, w - 108, 62, 'rust', T('Locked', 34, 0, 'st', 'right:0;text-align:center'), rot=-4, slant=8), slant=0)
    return P(x, y, w, h, 'dark' if lit else 'steel', pic + f'<span class="c st" style="left:{u(34)};right:{u(24)};top:auto;bottom:{u(60)};transform:none;white-space:normal;font-size:{u(41 if lit else 32)};line-height:1">{name}</span><span class="tx" style="left:{u(34)};bottom:{u(24)};font-size:{u(26)}">{sub}</span>', lit=lit, rot=rot, slant=0, window=win)
levels = scr('', wall('dark') + P(80, 48, 470, 92, 'cream', T('Level select', 54, 40), rot=-1) + frame(80, 210, 400, 740, 'load_l1', 'Outskirts', 'Cleared in 11:42', rot=-1) + frame(520, 180, 660, 790, 'load_l2', 'Junkyard to the Street', 'You are here', lit=True)
 + frame(1222, 214, 300, 730, 'load_l3', 'Outpost', 'Finish Level 2', locked=True, rot=1) + frame(1556, 206, 300, 740, 'load_boss', 'The Heart', 'Finish Level 3', locked=True, rot=-.7))

# ---- the rest
glow = '<div class="halo" style="left:{};top:{};width:{};height:{}"></div>'
item = scr('', wall('rivet', 4) + '<div class="shade v"></div>' + glow.format(u(760), u(-60), u(1200), u(1100)) + '<img class="rim hero" src="img/c_gatt_volley.webp" alt="Volley attachment" style="left:46cqw;top:9cqw;width:46cqw;transform:rotate(-4deg)">'
 + P(80, 560, 560, 128, 'cream', T('Volley', 96, 46), rot=-2, slant=20) + P(130, 676, 620, 96, 'rust', T('attachment', 62, 46), rot=1, slant=18) + f'<div class="tip" style="left:{u(100)};top:{u(820)};width:{u(800)}">Four barrels at once. Deadly close, useless far.</div>' + btn(96, 920, 420, 78, 'Clamp it on', True, size=40))
intro = scr('load_l3', '<div class="shade v"></div>' + glow.format(u(900), u(-100), u(1200), u(1200)) + '<img class="rim hero" src="img/p_brute.webp" alt="Brute" style="right:5cqw;bottom:-8cqw;height:61cqw">'
 + P(80, 150, 700, 190, 'rust', T('Brute', 150, 50), rot=-2, slant=26) + P(110, 372, 720, 136, 'cream', '<p class="pt" style="top:22%">Heavy walking gun: gatling fire, charges, backhands and stomps.</p>', rot=.6)
 + P(96, 560, 600, 74, 'dark', '<span class="wk"></span>' + T('Drum: stops the gun', 32, 74), rot=-.6) + P(130, 652, 600, 74, 'dark', '<span class="wk"></span>' + T('Back tank: big damage', 32, 74), rot=.6) + btn(96, 890, 280, 84, 'Fight', True, size=46), dim='filter:brightness(.5) saturate(.7)')
names = [('Jackal Claw', 1), ('Jackal Pouncer', 0), ('Scrap Kite', 0), ('Brute', 0), ('?????', 0), ('?????', 0)]
codex = scr('', wall('rivet', 9) + '<div class="shade v"></div>' + P(80, 56, 300, 92, 'cream', T('Codex', 56, 40), rot=-1) + glow.format(u(520), u(0), u(1000), u(1080)) + '<img class="rim" src="img/p_jackal_claw.webp" alt="Jackal Claw" style="left:28cqw;bottom:-3cqw;height:57cqw">'
 + ''.join(P(80 + (i % 2) * 18, 220 + i * 92, 440, 74, 'dark' if on else ['rust', 'steel', 'cream', 'rust', 'shutter', 'shutter'][i], T(t, 36, 40), lit=bool(on), rot=[-.8, .6, -.5, .9, -.6, .8][i]) for i, (t, on) in enumerate(names))
 + P(1380, 190, 470, 640, 'cream', '<p class="pt">Pack fighter that runs straight at you and swipes twice.</p><p class="pt" style="top:33%"><b>Weak point</b>The amber mask</p><p class="pt" style="top:55%"><b>How to beat it</b>Parry the cyan claws, then shoot the mask. Keep moving: they come in packs.</p>', rot=1, slant=0))
def upg():
    cols = [('Marksman', 'steel', 'c_gun_rifle', 'left:8%;top:9%;width:84%', ['Quick hands', 'Scavenger', 'Chain feed', 'Cold read', 'Deadeye or Domino'], 2),
            ('Skyline', 'rivet', 'i_grapple', 'left:31%;top:3%;width:38%', ['Hang time', 'Quick winch', 'Wind loader', 'Return charge', 'Comet or Hawk'], 1),
            ('Redline', 'steel', 'p_jackal_claw', 'left:16%;top:2.5%;width:33%', ['Slow burn', 'Riposte', 'Blood rush', 'Aftershock', 'Embers or Second round'], 0)]
    o = wall('dark', 2)
    for i, (n, k, im, st, sk, own) in enumerate(cols):
        inner = f'<img class="rim2" src="img/{im}.webp" alt="" style="{st}">' + P(36, 270, 400, 84, 'cream', T(n, 50, 36), rot=-1.4)
        inner += f'<div class="seam up" style="left:{u(92)};top:{u(372)};width:{u(560)}"><div class="bead"></div></div>'
        inner += ''.join(P(56 + (j % 2) * 14, 386 + j * 104, 470, 78, 'dark' if j < own else 'shutter' if j > own else 'rust', T(s, 30 if len(s) > 18 else 34, 36), lit=j < own, rot=[.5, -.6, .7, -.4, .5][j]) for j, s in enumerate(sk))
        o += P(40 + i * 622, 60, 592, 970, k, inner, rot=0, slant=0)
    return scr('', o + P(54, 22, 330, 66, 'dark', f'<span class="dg" style="left:{u(28)};top:{u(8)};font-size:{u(46)}">3</span>' + T('points', 34, 80), right=True, rot=1.5, lit=True))
pause = scr('hud', P(-60, -40, 860, 1000, 'shutter', ''.join(P(140 + [0, 16, 4, 20, 8][i], 290 + i * 104, w, 80, 'dark' if i == 0 else kinds[i], T(t, 38, 40), lit=i == 0, rot=[-.8, .6, -.6, .8, -.4][i]) for i, (t, w) in enumerate((('Resume', 340), ('Back to checkpoint', 540), ('Upgrades', 370), ('Options', 330), ('Quit to title', 420)))) + P(130, 130, 380, 106, 'cream', T('Paused', 66, 42), rot=-2), slant=0, rot=-.6)
 + '<img class="rim" src="img/c_gun_rifle.webp" alt="Your gun" style="right:3cqw;top:17cqw;width:49cqw">', dim='filter:brightness(.38) saturate(.6)')
death = scr('death', B + P(80, 640, 830, 170, 'shutter', T('Lights out', 124, 56, 'st dead'), rot=-2.5, slant=24) + btn(100, 868, 420, 92, 'Try again', True, size=50) + btn(560, 880, 360, 72, 'Quit to title', size=34, kind='rust', rot=1), dim='filter:brightness(.5) saturate(.75)')
def stat(x, v, n, w=250): return P(x, 850, w, 140, 'rivet', f'<span class="dg" style="left:0;right:0;text-align:center;top:{u(24)};font-size:{u(54)}">{v}</span><span class="c st" style="left:0;right:0;text-align:center;top:78%;font-size:{u(24)}">{n}</span>', window=(22, 18, w - 44, 70), slant=8)
clear = scr('clear', B + P(80, 650, 1010, 140, 'cream', T('Outskirts cleared', 82, 50), rot=-1.6, slant=22) + stat(90, '11:42', 'Time') + stat(362, '2/3', 'Remnants') + stat(634, '1/3', 'Secrets') + btn(1430, 880, 400, 96, 'Next level', True, size=50))
splash = scr('splash2', '', 'splash', 'id="splash"')
ending = scr('ending', P(90, 90, 620, 150, 'cream', T('It stopped', 88, 50), rot=-2, slant=20))

exec(open('part4.py', encoding='utf8').read())
exec(open('part5.py', encoding='utf8').read())

others = [(levels, 'Level select', 'Windows cut into scrap frames. The level you pick is powered. Locked ones have the shutter down.'),
 (item, 'New attachment', 'It turns in the welding light, then clamps onto your gun. The grapple and satchel get the same moment.'),
 (intro, 'First meeting', 'Big name, one line, and its weak points marked in amber like in the fight.'),
 (codex, 'Codex', 'The enemy stands in the arena you met it in. You can turn it, and it plays its attacks. Cyan marks what to parry and amber marks where to shoot, the same as in a fight.'),
 (pause, 'Pause', 'The fight freezes behind a hanging sign. Your gun stays lit, with what is loaded in each mode under it.'),
 (death, 'Death', 'The power cuts. The enemy that killed you stands over your gun, and one plate still works.'),
 (clear, 'Level clear', 'The camera lifts over the arena you emptied, with the numbers on old displays.'),
 (ending, 'Ending', 'Morning, the wreck fallen over, no maroon light anywhere. The words are a placeholder until you write yours.')]
rows = [('The giant wreck', 'Title and ending, standing over everything.'), ('The scrap sign', 'New. A real 3D object in the splash and title: each letter is cut from a different panel.'), ('The five enemies', 'Title, loading, first meetings, Codex, death.'), ('The boss chamber', 'Boss loading, level select, Codex.'), ('The gun and its attachments', 'Your hands, the ammo plate, new attachment, pause, Upgrades.'), ('Our painted metal', 'Every button, frame and panel is cut from the textures already on the levels.'), ('The arenas', 'Loading, level select, pause, level clear.')]
html = open('page2.html', encoding='utf8').read()
for k, v in {'CSS': open('page2.css', encoding='utf8').read(), 'TITLE': title, 'HUD': hud, 'LOAD': load, 'STATES': states, 'TREE': tree, 'TDATA': tdata, 'SPLASH': splash, 'OTHERS': ''.join(f'<div class="z">{s}{cap(h, p)}</div>' for s, h, p in others),
             'ROWS': ''.join(f'<tr><th>{a}</th><td>{b}</td></tr>' for a, b in rows), 'LV': json.dumps(LV, ensure_ascii=False),
             'KIT': scr('', ''.join(P(60 + (i % 3) * 620, 60 + i // 3 * 190, 540, 120, 'dark' if l else k, T(t, 50, 44), lit=l, rot=[-.8, .6, -.4, .7, -.6, .5][i]) for i, (k, t, l) in enumerate((('cream', 'Enamel', 0), ('rust', 'Rust', 0), ('steel', 'Steel', 0), ('shutter', 'Shut', 0), ('rivet', 'Riveted', 0), ('dark', 'Powered', 1)))) + f'<div class="seam" style="left:{u(60)};top:{u(440)};width:{u(1780)}"><div class="bead"></div></div>', 'kit')}.items():
    html = html.replace('@@' + k + '@@', v)
v = ''
for m_ in ('pistol', 'rifle', 'volley'):
    v += f"--{m_}:url(data:image/png;base64,{base64.b64encode(open(f'../img/sil_{m_}.png', 'rb').read()).decode()});"
html = html.replace(':root{', ':root{' + v, 1)
def emb(p):
    t = {'webp': 'image/webp', 'woff2': 'font/woff2', 'ttf': 'font/ttf'}[p.split('.')[-1]]
    return f'data:{t};base64,' + base64.b64encode(open(p, 'rb').read()).decode()
shutil.copy('../font/saira.woff2', 'font/saira.woff2')
# images used more than once are kept once, and filled in by script
srcs = re.findall(r'src="(img/\w+\.webp)"', html)
pool = {s: f'i{i}' for i, s in enumerate(dict.fromkeys(srcs + [f'img/{k}.webp' for k in LV]))}
html = re.sub(r'src="(img/\w+\.webp)"', lambda m: f'data-s="{pool[m.group(1)]}"', html)
html = html.replace('@@POOL@@', '{' + ','.join(f'{i}:"{emb(s)}"' for s, i in pool.items()) + '}').replace('@@LKEY@@', json.dumps({k: pool[f'img/{k}.webp'] for k in LV}))
html = re.sub(r'(?:img|font)/\w+\.(?:webp|woff2|ttf)', lambda m: emb(m.group(0)), html)
open('../Anomaly UI redesign v2 maroon.html', 'w', encoding='utf8').write(html)
print(round(len(html) / 1e6, 1), 'MB', len(pool), 'pictures')
