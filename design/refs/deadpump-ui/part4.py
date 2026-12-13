# ---- Rage and low health: different colour, shape, motion and word (exec'd inside build2.py after the hud)
import math, random
def edge(t):
    """A point on the 1920x1080 border, t from 0 to 1."""
    d = t * 6000
    return (d, 0) if d < 1920 else (1920, d - 1920) if d < 3000 else (4920 - d, 1080) if d < 4920 else (0, 6000 - d)
def ink_edge():
    r = random.Random(5); pts = []
    for i in range(96):
        x, y = edge(i / 96); k = r.uniform(.02, .05) if i % 2 else r.uniform(.1, .24)
        pts.append(f'{x + (960 - x) * k:.0f} {y + (540 - y) * k:.0f}')
    return f'<svg class="inkfx" viewBox="0 0 1920 1080" preserveAspectRatio="none"><path fill="#13070a" fill-rule="evenodd" d="M-9-9H1929V1089H-9ZM{"L".join(pts)}Z"/></svg>'
def streaks():
    r = random.Random(8); o = ''
    for i in range(84):
        x, y = edge((i + r.random() * .8) / 84); k = r.uniform(.12, .34); a = math.atan2(540 - y, 960 - x) + math.pi / 2; w = r.uniform(5, 17)
        o += f'<path fill="{r.choice(["#ff2d3a", "#ff2d3a", "#c4101f", "#ff8a7a"])}" d="M{x - math.cos(a) * w:.0f} {y - math.sin(a) * w:.0f}L{x + math.cos(a) * w:.0f} {y + math.sin(a) * w:.0f}L{x + (960 - x) * k:.0f} {y + (540 - y) * k:.0f}Z"/>'
    return f'<svg class="redfx" viewBox="0 0 1920 1080" preserveAspectRatio="none">{o}</svg>'
hud = hud.replace('<div class="ragefx"></div>', '<div class="drain"></div>' + ink_edge() + '<div class="ragefx"></div>' + streaks())
hud = hud[:-6] + P(56, 228, 250, 52, 'cream', T('Low health', 27, 28), slant=8, bottom=True, cls='tagl', rot=-1) + P(412, 18, 150, 56, 'dark', T('Rage', 32, 28), slant=8, bottom=True, cls='tagr', rot=1) + '</div>'
def still(cls, hp, rb):
    t = hud.replace('id="hud"', '').replace('class="s hud"', f'class="s hud {cls}"').replace('data-hp', 'data-h').replace('>100<', f'>{hp}<').replace('data-rb style="width:42%"', f'style="width:{rb}%"').replace('>12<', '>25<').replace('>∞<', '>150<').replace('class="sil"', 'class="sil" style="--m:var(--rifle)"')
    t = re.sub(r'<img class="vm[^"]*" data-m="(pistol|volley)"[^>]*>', '', t).replace('vm offm', 'vm')
    return re.sub(r'<g data-x="(pistol|volley)">.*?</g>', '', t)
states = '<div class="pair st4">' + ''.join(f'<div>{still(c, hp, rb)}<div class="cap"><h3>{h}</h3><p>{p}</p></div></div>' for c, hp, rb, h, p in (
    ('low', 18, 42, 'Low health: the power is failing', 'Dark jagged edges close in and the colour drains out of the sides. The health plate grows and flickers with your heartbeat. Red stays reserved for Rage.'),
    ('rage', 100, 100, 'Rage: everything runs hot', 'Red streaks rush in from the edges and the colours stay at full strength. The weld seam burns red and drains as Rage runs out.'))) + '</div>'

# ---- pause
def slot(i, m, name, am, rs, on):
    return P(806 + i * 356, 700, 330, 168, 'dark' if on else 'steel', T(f'<b>{i + 1}</b>{name}', 30, 24, 'st', 'top:21%') + f'<div class="sil" style="--m:var(--{m});left:{u(32)};top:{u(66)};width:{u(158)};height:{u(76)};{"" if on else "background:#141012"}"></div>'
             + f'<span class="{"dg" if on else "c st"}" style="right:{u(24)};top:{u(78 if on else 104)};left:auto;font-size:{u(56 if on else 40)}">{am}</span>', lit='soft' if on else False, slant=12, rot=[-.6, .4, -.4][i])
hang = '<svg class="cab" viewBox="0 0 1920 1080" fill="none" stroke="#141012" stroke-width="8"><path d="M214-10V300M214 350V880M560-10V300M560 350V790"/></svg>'
pause = scr('hud', '<div class="dusk"></div>' + hang + P(120, 96, 500, 130, 'cream', T('Paused', 82, 56), rot=-1.6, slant=20)
 + ''.join(P(140, 290 + i * 104, 490, 82, 'dark' if i == 0 else 'steel', T(t, 38, 42), lit=i == 0, rot=[-.7, .5, -.5, .6, -.4][i], slant=14) for i, t in enumerate(('Resume', 'Back to checkpoint', 'Upgrades', 'Codex', 'Options')))
 + P(140, 846, 290, 62, 'steel', T('Quit to title', 28, 34), rot=.6, slant=10) + f'<div class="note" style="left:{u(148)};bottom:{u(60)}">Level 3, Checkpoint Rampart</div>'
 + '<div class="halo" style="left:38cqw;top:-4cqw;width:62cqw;height:42cqw;opacity:.18"></div><img class="rim" src="img/c_gun_rifle.webp" alt="Your gun" style="left:41cqw;top:8cqw;width:56cqw;transform:rotate(-4deg)">'
 + slot(0, 'pistol', 'Pistol', '12', '', False) + slot(1, 'rifle', 'Rifle', '25', '', True) + slot(2, 'volley', 'Volley', '4', '', False)
 + P(806, 902, 260, 62, 'steel', T('<b>E</b> Grapple', 27, 26), slant=10, rot=.5) + P(1090, 902, 290, 62, 'steel', T('<b>G</b> Satchel 2', 27, 26), slant=10, rot=-.5), dim='filter:brightness(.62) saturate(.7) blur(.2cqw)')

# ---- codex
def head(n, box, name):
    a = Image.open(f'../img/p_{n}.webp').convert('RGBA'); w, h = a.size
    s = box[2] * w; x, y = box[0] * w - s / 2, box[1] * h - s / 2
    c = Image.new('RGBA', (int(s), int(s)), (0, 0, 0, 0)); c.paste(a, (-int(x), -int(y))); c.resize((260, 260)).save(f'img/h_{name}.webp', quality=88)
for n, b in (('jackal_claw', (.5, .4, .5)), ('jackal_pouncer', (.57, .43, .36)), ('scrap_kite', (.5, .5, .42)), ('brute', (.52, .16, .42)), ('herald', (.5, .22, 1.0))): head(n, b, n)
shutil.copy('../img/p_jackal_claw.webp', 'img/p_jackal_claw.webp')
rowsc = [('Jackal Claw', 'jackal_claw', 'dark'), ('Jackal Pouncer', 'jackal_pouncer', 'steel'), ('Scrap Kite', 'scrap_kite', 'steel'), ('Brute', 'brute', 'steel'), ('Not met yet', 'herald', 'shutter'), ('Not met yet', '', 'shutter')]
def row(i, t, im, k):
    clip = 'clip-path:inset(33% 0 0 0);' if im == 'jackal_pouncer' else ''
    pic = f'<img src="img/h_{im}.webp" alt="" style="{clip}left:{u(14)};bottom:{u(5)};width:{u(122)};height:{u(122)};{"filter:brightness(0)" if k == "shutter" else ""}">' if im else f'<span class="dg" style="left:{u(48)};top:{u(18)};font-size:{u(64)};color:#efccd5;text-shadow:none">?</span>'
    return P(84, 226 + i * 130, 480, 92, k, pic + T(t, 33, 150), lit=i == 0, rot=[-.6, .5, -.4, .6, -.5, .4][i], slant=12)
def call(x, y, x2, col, word, sub):
    return (f'<svg class="cab" viewBox="0 0 1920 1080" fill="none"><g stroke="#141012" stroke-width="13"><circle cx="{x}" cy="{y}" r="34"/><path d="M{x + 34} {y}H{x2}"/></g><g stroke="{col}" stroke-width="6"><circle cx="{x}" cy="{y}" r="34"/><path d="M{x + 34} {y}H{x2}"/></g></svg>'
            + P(x2 - 4, y - 62, 1860 - x2, 124, 'dark', T(word, 34, 34, 'st', 'top:33%') + f'<span class="c" style="left:{u(34)};top:70%;font-size:{u(27)};font-weight:600;color:#ffdce5">{sub}</span>', slant=12))
codex = scr('load_l1', '<div class="dusk"></div>' + '<div class="halo" style="left:29cqw;top:-2cqw;width:46cqw;height:58cqw;opacity:.4"></div>' + P(80, 56, 330, 100, 'cream', T('Codex', 62, 46), rot=-1.2)
 + ''.join(row(i, *r) for i, r in enumerate(rowsc)) + '<img class="rim" src="img/p_jackal_claw.webp" alt="Jackal Claw" style="left:32cqw;top:1.4cqw;height:52cqw">'
 + call(684, 196, 1392, '#36f0ff', 'Parry the claws', 'They flash cyan first') + call(1014, 478, 1392, '#ffb21f', 'Shoot the mask', 'Its weak point')
 + P(1392, 640, 468, 300, 'dark', f'<p class="lt">Pack fighter that runs straight at you and swipes twice. Keep moving: they come in packs.</p><span class="dg" style="left:{u(34)};bottom:{u(34)};font-size:{u(64)}">60</span><span class="c st" style="left:{u(130)};top:auto;bottom:{u(34)};transform:none;font-size:{u(30)}">Health</span>', slant=14)
 + P(690, 892, 600, 136, 'cream', T('Jackal Claw', 78, 46), rot=-1.2, slant=20), dim='filter:brightness(.5) saturate(.65) blur(.35cqw)')
