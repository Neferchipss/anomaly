# ---- the skill tree (D-005 as it is in the game: 2 x 1 point, 2 x 2 points, then a 3 point choice). exec'd inside build2.py
LANES = [('Marksman', 'c_gun_rifle', (34, 186, 366), [
            ('Quick hands', 'After a weak point kill, switch guns almost twice as fast for a moment.'), ('Scavenger', 'Ammo from pistol weak point kills flies to you, and there is more of it.'),
            ('Chain feed', 'A weak point kill refills the magazine in your hands from your reserve.'), ('Cold read', 'Weak point hits on staggered enemies fill Rage 50% faster.'),
            ('Deadeye', 'Hit three weak points in a row with the pistol and the next shot goes through three enemies.'), ('Domino', 'Killing a small enemy by its weak point staggers the small ones standing near it.')]),
         ('Skyline', 'i_grapple', (124, 150, 190), [
            ('Hang time', 'Hit a weak point in the air and you hang there for a moment.'), ('Quick winch', 'You can use the same grapple point again after 0.8 seconds instead of 2.'),
            ('Wind loader', 'Guns you are not holding reload much faster while you grapple or blast jump.'), ('Return charge', 'Kill by a weak point before you land from a blast jump and you get the satchel back.'),
            ('Comet', 'Landing from a grapple or blast jump knocks down the small enemies around you.'), ('Hawk', 'In the air the rifle shoots dead straight and the volley reaches further.')]),
         ('Redline', 'side_volley', (28, 148, 400), [
            ('Slow burn', 'Rage waits 10 seconds before it starts to drain, instead of 6.'), ('Riposte', 'A parry gives 12 Rage instead of 8.'),
            ('Blood rush', 'During Rage, a weak point kill gives your dash back at once.'), ('Aftershock', 'The Rage burst reaches 10 metres instead of 8, and keeps Herald cables cut for longer.'),
            ('Second round', 'If your Rage shot kills by a weak point, another one at half strength is loaded.'), ('Embers', 'Three weak point kills in one Rage and the bar starts again at 30.')])]
shutil.copy('../img/side_volley.webp', 'img/side_volley.webp')
NW, NH, ROWS = 202, 88, (452, 644, 838)
def node(l, k, name):
    r = k // 2; cx = 284 + l * 456; x = cx + (-NW - 6 if k % 2 == 0 else 6); y = ROWS[r]
    pics = ''.join(pimg(NW, NH, kd, lt, 10, l * 7 + k, None, c) for c, kd, lt in (('a0', 'shutter', False), ('a1', 'steel', False), ('a2', 'dark', 'soft')))
    bolts = ''.join('<i></i>' for _ in range(r + 1))
    return (f'<button class="nd" data-n="{l}{k}" aria-label="{name}" style="left:{u(x)};top:{u(y)};width:{u(NW)};height:{u(NH)}">{pics}<span class="c st" style="left:0;right:0;text-align:center;top:37%;font-size:{u(21.5)}">{name}</span><span class="bolts" style="top:{u(57)}">{bolts}</span>'
            f'<svg class="cur" viewBox="0 0 250 124" fill="none" stroke-width="7"><path d="M4 34V4H34M216 4H246V34M246 90V120H216M34 120H4V90"/></svg></button>')
def wires(l):
    cx = 284 + l * 456; o = ''
    for k in range(6):
        r = k // 2; nx = cx + (-1 if k % 2 == 0 else 1) * (NW / 2 + 6); y = ROWS[r]; j = y - 52 if r else 426
        d = [(f'M{cx} {j if r else 380}V{j}H{nx}V{y}', '')]
        if r < 2: d.append((f'M{nx} {y + NH}V{ROWS[r + 1] - 52}H{cx}', 'o'))
        o += ''.join(f'<g data-w="{l}{k}"><path class="w0" d="{p}"/><path class="w1" d="{p}"/></g>' for p, _ in d)
    return o
def lane(l, name, im, box, nodes):
    cx = 284 + l * 456
    return (f'<img class="rim{" hotrim" if l == 2 else ""}" src="img/{im}.webp" alt="" style="left:{u(cx - 215 + box[0])};top:{u(box[1])};width:{u(box[2])}">' + ''.join(node(l, k, n[0]) for k, n in enumerate(nodes))
            + P(cx - 140, 326, 280, 70, 'cream', T(name, 40, 0, 'st', 'right:0;text-align:center'), rot=[-1.2, .8, -.8][l], slant=12)
            + f'<span class="or" style="left:{u(cx - 60)};width:{u(120)};top:{u(ROWS[2] + NH + 16)}">Pick one</span>')
tree = scr('load_boss', '<div class="dusk deep"></div><svg class="cab wr" viewBox="0 0 1920 1080" fill="none">' + ''.join(wires(l) for l in range(3)) + '</svg>'
 + P(80, 40, 420, 92, 'cream', T('Upgrades', 58, 44), rot=-1) + ''.join(lane(l, *x) for l, x in enumerate(LANES))
 + P(1440, 40, 410, 92, 'dark', f'<span class="dg" data-pts style="left:{u(34)};top:{u(16)};font-size:{u(68)}">3</span>' + T('points', 38, 130), rot=.6)
 + P(1440, 180, 410, 640, 'dark', '<span class="dl" data-dl></span><span class="dn st" data-dn></span><p class="dt" data-dt></p><p class="dr" data-dr></p>', slant=0)
 + '<button class="buy" data-buy style="left:%s;top:%s;width:%s;height:%s">' % (u(1440), u(852), u(410), u(94)) + pimg(410, 94, 'dark', True, 14, 5, None, 'b1') + pimg(410, 94, 'shutter', False, 14, 5, None, 'b0') + f'<span class="c st" data-bt style="left:0;right:0;text-align:center;font-size:{u(40)}"></span></button>'
 + f'<div class="note" style="left:{u(86)};bottom:{u(48)};font-size:{u(27)}">Swapping is free. Open it any time between fights.</div>', 'tree', 'id="tree"', 'filter:brightness(.42) saturate(.6) blur(.4cqw)')
tdata = json.dumps([[n, [list(x) for x in nodes]] for n, _, _, nodes in LANES], ensure_ascii=False)
