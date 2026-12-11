import re
p='levels/level1/l1_camp_dressing.tscn'
s=open(p).read()
drop=['BarrelR1a','BarrelR1b','BarrelR3a','BarrelR3b','TarpR3','TarpR2','TarpR4','CrateR4','LanternR4','BarrelC1','BarrelC3a','BarrelC3b','TarpC3','TankC2','CrateA1','TarpA2']
blocks=re.split(r'\n\n(?=\[node)',s)
out=[]
for b in blocks:
    m=re.match(r'\[node name="(\w+)"',b)
    if m and m.group(1) in drop: continue
    if m and m.group(1)=='BarrelA2a':
        b=b.replace('BarrelA2a','LanternA2').replace('2_barrel','6_lantern')
    out.append(b)
open(p,'w').write('\n\n'.join(out))
