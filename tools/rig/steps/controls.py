# Step 5, controls (Blender). Animation controls on the skinned rig (all non-deform, so they never reach the game):
#   - leg IK: 2-bone chain on shin_L/R to foot_ik_L/R with knee_pole_L/R; the foot copies the IK target's rotation;
#     the pole angle is SOLVED (1 deg sweep) so switching IK on does not move the rest pose;
#   - the character's extra constraints (e.g. Jackal pistons: the cylinder Damped-Tracks the pack socket, the rod
#     Stretches-To the cylinder, no volume change, so it telescopes instead of distorting).
# Arms stay FK: the actions author them by target with anim_lib.aim_arm (a 2-bone solver keyed as FK rotations).
# Run: blender -b <work>/<name>_skinned.blend --python tools/rig/steps/controls.py -- <character.json>
# Out: <name>_controls.blend. Check by posing it (lunge, arms over the head, spine twist): the rest pose doesn't move
# when IK turns on, knees don't pop, stretch-to parts stay under ~2x their modelled length.
import bpy, math, os, sys
from mathutils import Vector
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP

cfg = rigcfg.load()
arm = MP.rig(cfg); ad = arm.data
bpy.context.view_layer.objects.active = arm
for o in bpy.data.objects: o.select_set(o == arm)
if cfg.sub('controls.leg_ik', True):
    bpy.ops.object.mode_set(mode='EDIT'); eb = ad.edit_bones
    for sd in 'LR':
        f = eb[f'foot_{sd}']
        ik = eb.get(f'foot_ik_{sd}') or eb.new(f'foot_ik_{sd}')
        ik.head = f.head.copy(); ik.tail = f.tail.copy(); ik.roll = f.roll; ik.parent = eb['root']; ik.use_deform = False
        pole = eb.get(f'knee_pole_{sd}') or eb.new(f'knee_pole_{sd}')
        pole.head = eb[f'shin_{sd}'].head + Vector((0, 0.6, 0)); pole.tail = pole.head + Vector((0, 0.1, 0))
        pole.parent = eb['root']; pole.use_deform = False
    bpy.ops.object.mode_set(mode='POSE')
    for sd in 'LR':
        pb = arm.pose.bones[f'shin_{sd}']
        c = pb.constraints.get('IK') or pb.constraints.new('IK')
        c.target = arm; c.subtarget = f'foot_ik_{sd}'; c.pole_target = arm; c.pole_subtarget = f'knee_pole_{sd}'
        c.chain_count = 2; c.use_tail = True; c.use_stretch = False; pb.ik_stretch = 0
        fp = arm.pose.bones[f'foot_{sd}']
        cr = fp.constraints.get('Copy Rotation') or fp.constraints.new('COPY_ROTATION'); cr.target = arm; cr.subtarget = f'foot_ik_{sd}'
    bpy.ops.object.mode_set(mode='OBJECT')

    def rest_err(sd, ang):
        arm.pose.bones[f'shin_{sd}'].constraints['IK'].pole_angle = ang
        bpy.context.view_layer.update()
        pb = arm.pose.bones[f'shin_{sd}']; b = ad.bones[f'shin_{sd}']
        return sum((pb.matrix.col[i].to_3d() - b.matrix_local.col[i].to_3d()).length for i in range(3))
    for sd in 'LR':
        best = min((rest_err(sd, math.radians(a)), a) for a in range(-180, 180))
        rest_err(sd, math.radians(best[1])); print("pole", sd, best[1], "deg, rest error", round(best[0], 5))
bpy.ops.object.mode_set(mode='POSE')
for c in cfg.sub('controls.constraints', []):
    for sd in ('LR' if '{s}' in c['bone'] else ' '):
        pb = arm.pose.bones[c['bone'].format(s=sd)]
        k = pb.constraints.new(c['type']); k.target = arm; k.subtarget = c['subtarget'].format(s=sd)
        if 'head_tail' in c: k.head_tail = c['head_tail']
        if 'volume' in c: k.volume = c['volume']
bpy.ops.object.mode_set(mode='OBJECT')
for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
MP.save(cfg, 'controls')
