"""Builds the opening film's two tracks from sounds the game already has (#2300).

    python game/audio/cinematic/film/build_mix.py [--full mix.ogg]

opening_music.ogg: the old score and the game's music, ridden so it sits UNDER_DB under each voice line and is
full in the gaps. opening_sfx.ogg: the effects of every shot, at the times the shots' own scripts use.
The voice lines and their times are read from ui/film/opening/opening_film.tres. `--full` also writes all three
mixed, as a listening copy. Needs ffmpeg and numpy.
"""
import argparse
import re
import subprocess
from functools import lru_cache
from pathlib import Path

import numpy as np

SR = 48000
LENGTH = 65.0
GAME = Path(__file__).resolve().parents[3]
AUDIO = GAME / "audio"
FILM = GAME / "ui/film/opening/opening_film.tres"
HERE = Path(__file__).resolve().parent

# Music RMS under the voice's RMS while a line is spoken (the task: 8 to 10 dB).
UNDER_DB = 9.0
# Effects stay at least this far under each line.
SFX_UNDER_DB = 7.5


def db(x: np.ndarray) -> float:
    return float(20 * np.log10(np.sqrt(np.mean(np.square(x))) + 1e-9))


def gain(d: float) -> float:
    return float(10 ** (d / 20))


@lru_cache(maxsize=None)
def load(name: str, filters: str = "") -> np.ndarray:
    """Stereo float32 at SR. `filters` is an ffmpeg -af chain (pitch, low-pass...)."""
    probe = ["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", str(AUDIO / name)]
    channels = int(subprocess.run(probe, capture_output=True, check=True, text=True).stdout.split()[0])
    cmd = ["ffmpeg", "-v", "error", "-i", str(AUDIO / name)]
    if filters:
        cmd += ["-af", filters]
    cmd += ["-f", "f32le", "-ac", str(min(channels, 2)), "-ar", str(SR), "-"]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    data = np.frombuffer(raw, np.float32).reshape(-1, min(channels, 2))
    # The engine plays a mono file at full level in both ears; ffmpeg's own up-mix would take 3 dB off.
    return np.repeat(data, 2 // data.shape[1], axis=1).copy()


def pitch(semitones: float, lowpass: int = 0, highpass: int = 0) -> str:
    """Tape-style pitch shift (length changes with it), then filters."""
    chain = ["aresample=48000", "asetrate=%d" % round(SR * 2 ** (semitones / 12)), "aresample=48000"]
    if lowpass:
        chain.append("lowpass=f=%d" % lowpass)
    if highpass:
        chain.append("highpass=f=%d" % highpass)
    return ",".join(chain)


class Track:
    def __init__(self) -> None:
        self.data = np.zeros((int(LENGTH * SR), 2), np.float32)

    def add(self, name: str, at: float, peak: float = -6.0, dur: float = 0.0, start: float = 0.0,
            fade_in: float = 0.005, fade_out: float = 0.05, filters: str = "", pan: float = 0.0,
            loop: bool = False) -> None:
        """Places `name` at `at` seconds, its loudest 50 ms at `peak` dBFS (RMS)."""
        src = load(name, filters)[int(start * SR):]
        if loop and dur:
            src = np.tile(src, (int(np.ceil(dur * SR / len(src))), 1))
        if dur:
            src = src[:int(dur * SR)]
        src = src.copy()
        win = int(0.05 * SR)
        loudest = max(db(src[i:i + win]) for i in range(0, max(1, len(src) - win), win))
        src *= gain(peak - loudest)
        a, b = min(int(fade_in * SR), len(src)), min(int(fade_out * SR), len(src))
        if a:
            src[:a] *= np.linspace(0, 1, a, dtype=np.float32)[:, None]
        if b:
            src[-b:] *= np.linspace(1, 0, b, dtype=np.float32)[:, None]
        src[:, 0] *= min(1.0, 1.0 - pan)
        src[:, 1] *= min(1.0, 1.0 + pan)
        first = int(at * SR)
        src = src[:max(0, len(self.data) - first)]
        self.data[first:first + len(src)] += src


def voice_lines() -> list[tuple[float, np.ndarray]]:
    text = FILM.read_text(encoding="utf-8")
    pairs = re.findall(r'voice_path = "res://audio/(cinematic/film/voice/line_\d+\.ogg)"\s*\nstart = ([\d.]+)', text)
    return [(float(start), load(path)) for path, start in pairs]


# ---------------------------------------------------------------- music
def music_bed() -> np.ndarray:
    """The arrangement, before its level is ridden. Every part is placed at full level."""
    m = Track()
    score = "cinematic/film/opening_score.ogg"
    title = "music/menu/title.ogg"
    low = "music/boss_heart/boss_p1_low.ogg"
    horn = "music/boss_heart/boss_p1_horn.ogg"
    gtr = "music/boss_heart/boss_p1_gtr.ogg"
    p2 = "music/boss_heart/boss_p2.ogg"
    p3 = "music/boss_heart/boss_p3.ogg"
    build = "music/boss_heart/boss_finisher.ogg"
    hit = "music/boss_heart/boss_finisher_hit.ogg"
    credits = "music/menu/credits.ogg"
    # 0-15: the title theme's pump thuds and wind, the lone guitar of the credits over the wreck.
    m.add(title, 0.0, -14, dur=11.0, fade_out=2.0)
    m.add(credits, 4.0, -18, dur=12.0, fade_in=2.0, fade_out=2.0)
    m.add(score, 0.0, -18, dur=20.0, fade_out=1.5)
    # 10-28: a slow pulse, the horn drone joining in the lab, the drums up on the tank burst.
    m.add(low, 9.5, -17, dur=19.5, fade_in=3.0, fade_out=1.5, filters="lowpass=f=900")
    m.add(horn, 14.0, -17, dur=15.0, start=4.0, fade_in=3.0, fade_out=2.0)
    m.add(gtr, 22.5, -18, dur=6.5, fade_in=2.0, fade_out=1.0)
    m.add(hit, 26.95, -10)
    # 28-36: falls away to a drone under the needle.
    m.add(title, 28.0, -17, dur=9.0, start=12.0, fade_in=1.0, fade_out=1.5, filters="lowpass=f=600")
    m.add(score, 28.5, -16, start=18.0, dur=8.0, fade_in=1.0, fade_out=1.0)
    # 36-46: climbs with the machine: heartbeat drums, guitars, then the finisher's build into the sign.
    m.add(low, 36.0, -13, dur=6.0, start=6.0, fade_in=0.5, fade_out=0.5)
    m.add(horn, 36.0, -14, dur=8.0, fade_in=1.0, fade_out=0.5)
    m.add(gtr, 39.0, -12, dur=7.0, start=8.0, fade_in=1.0, fade_out=0.3)
    m.add(build, 39.0, -10, dur=7.45, start=7.55, fade_in=2.0, fade_out=0.02)
    # 46.45: the DEADPUMP sign.
    m.add(hit, 46.45, -6)
    m.add(p2, 46.45, -10, dur=11.2, fade_out=0.3)
    # 57.5-62: the drums stop dead; a low drone and the rise into "Get up".
    m.add(title, 57.4, -15, dur=4.0, start=6.0, fade_in=0.2, fade_out=0.5, filters="lowpass=f=500")
    m.add(build, 57.9, -13, dur=4.1, start=10.9, fade_in=3.0, fade_out=0.02)
    # 62: full metal to the end.
    m.add(hit, 62.0, -5)
    m.add(p3, 62.0, -8, dur=3.0, fade_out=0.15)
    return m.data


def smooth(curve: np.ndarray, seconds: float) -> np.ndarray:
    n = max(1, int(seconds * SR))
    pad = np.pad(curve, (n // 2, n - n // 2), mode="edge")
    total = np.cumsum(pad, dtype=np.float64)
    return ((total[n:] - total[:-n]) / n)[:len(curve)]


def ride(bed: np.ndarray, lines: list[tuple[float, np.ndarray]]) -> np.ndarray:
    """Gain rides: a target level per second of film outside the voice, UNDER_DB under each line inside it."""
    # First even out the bed (its sources have holes), against the level each part of the film wants.
    points = [(0.0, -18.0), (10.0, -18.0), (20.0, -17.0), (26.9, -14.0), (28.5, -20.0), (36.0, -16.0),
              (39.0, -14.0), (44.0, -11.0), (46.4, -11.0), (46.45, -10.0), (48.0, -12.0), (57.5, -12.0),
              (57.7, -19.0), (60.0, -17.0), (61.9, -12.0), (62.0, -9.0), (65.0, -10.0)]
    times = np.arange(len(bed)) / SR
    target = np.interp(times, [p[0] for p in points], [p[1] for p in points])
    hop = SR // 20
    centres = np.arange(0, len(bed), hop)
    level = np.array([db(bed[max(0, c - SR // 2):c + SR // 2]) for c in centres])
    have = np.interp(np.arange(len(bed)), centres, level)
    lift = np.clip(target - have, -18.0, 24.0)
    out = bed * (10 ** (smooth(lift, 0.3) / 20)).astype(np.float32)[:, None]
    # Then dip for the voice. Twice: the ramps of one line overlap its neighbour's window.
    for _ in range(3):
        trim = np.zeros(len(out))
        for start, voice in lines:
            a, b = int(start * SR), int(start * SR) + len(voice)
            want = db(voice) - UNDER_DB
            delta = want - db(out[a:b])
            before, after = a - int(0.2 * SR), b + int(0.25 * SR)
            ramp = np.ones(after - before)
            up, down = a - before, after - b
            ramp[:up] = np.linspace(0, 1, up)
            ramp[-down:] = np.linspace(1, 0, down)
            span = trim[before:after]
            trim[before:after] = np.where(np.abs(delta * ramp) > np.abs(span), delta * ramp, span)
        out = out * (10 ** (trim / 20)).astype(np.float32)[:, None]
    return out


# ---------------------------------------------------------------- effects
def effects() -> np.ndarray:
    fx = Track()
    amb = "sfx/ambience/sfx_amb_"
    heart = "sfx/player/sfx_player_heartbeat_low_health_01.ogg"
    sand = "sfx/player/sfx_player_footstep_sand_01.ogg"
    enemy = "sfx/enemies/sfx_enemy_"
    boss = "sfx/boss/sfx_boss_"
    world = "sfx/world/sfx_"

    def breathe(first: float, last: float, level: float, every: float = 2.6) -> None:
        """Slow breaths made of the wind: in, out."""
        at = first
        while at + 1.6 <= last:
            fx.add(amb + "l1_wind_loop_01.ogg", at, level - 3, dur=0.7, fade_in=0.45, fade_out=0.2,
                   filters="highpass=f=500,lowpass=f=1800")
            fx.add(amb + "l1_wind_loop_01.ogg", at + 0.85, level, dur=0.9, start=3.0, fade_in=0.15, fade_out=0.65,
                   filters="highpass=f=300,lowpass=f=1100")
            at += every

    # s01, dusk: wind, the pack's steps crossing far off, one of them breathing.
    fx.add(amb + "l1_wind_loop_01.ogg", 0.0, -22, dur=10.0, fade_in=0.5, fade_out=1.0)
    for i in range(16):
        fx.add(sand, 0.2 + i * 0.27 + (i % 3) * 0.04, -27 + (i % 4), filters=pitch(-4 - i % 3, lowpass=1600),
               pan=0.5 - i / 16)
    fx.add(enemy + "claw_presence_loop_01.ogg", 1.0, -29, dur=3.4, fade_in=1.0, fade_out=0.8,
           filters="lowpass=f=1200")
    # s02, the wreck at dawn.
    fx.add(amb + "l2_wind_loop_01.ogg", 4.5, -23, dur=5.8, fade_in=1.0, fade_out=0.8)
    fx.add(amb + "wreck_groan_01.ogg", 5.3, -18, fade_in=0.3, fade_out=0.8)
    fx.add(amb + "l5_core_groan_01.ogg", 7.8, -22, filters=pitch(-5), fade_in=0.5, fade_out=0.6)
    # s03, inside the heart: the hum, the Amber falling.
    fx.add(amb + "l5_interior_loop_01.ogg", 10.0, -21, dur=5.0, fade_in=0.6, fade_out=0.4)
    fx.add(amb + "l2_conduit_hum_loop_01.ogg", 10.0, -23, dur=5.0, fade_in=1.5, fade_out=0.4, filters=pitch(-7),
           loop=True)
    fx.add(world + "world_vent_hiss_rise_01.ogg", 11.0, -25, filters=pitch(-9, lowpass=3000), fade_in=0.8,
           fade_out=0.8)
    fx.add(amb + "l5_core_groan_01.ogg", 12.4, -19, fade_out=0.6)
    # s04, the lab: one lamp humming, a hand on the rail.
    fx.add(amb + "l4_floodlight_hum_loop_01.ogg", 15.0, -23, dur=5.0, fade_in=0.05, fade_out=0.3, loop=True)
    fx.add(amb + "l4_radio_static_01.ogg", 15.4, -32, dur=3.0, fade_in=0.5, fade_out=0.5)
    fx.add(amb + "l2_cable_creak_01.ogg", 16.8, -18, filters=pitch(5, highpass=250), dur=1.2, fade_out=0.4)
    fx.add(world + "world_chute_clang_02.ogg", 18.7, -27, filters=pitch(6), dur=0.6, fade_out=0.3)
    # s05a, a Jackal's back: breath, the tank bubbling.
    fx.add(enemy + "pouncer_hiss_loop_01.ogg", 20.0, -20, dur=3.0, fade_in=0.2, fade_out=0.2, loop=True)
    fx.add(amb + "l2_conduit_hum_loop_01.ogg", 20.0, -24, dur=3.0, filters=pitch(7, lowpass=2500), fade_out=0.2)
    fx.add(enemy + "claw_snarl_02.ogg", 21.4, -20, filters=pitch(-3, lowpass=3500), dur=1.3, fade_out=0.3)
    # s05b, the pack under the storm, the strike at 24.35.
    fx.add(amb + "l3_wind_loop_01.ogg", 23.0, -21, dur=3.2, fade_in=0.2, fade_out=0.4)
    fx.add(enemy + "brute_presence_loop_01.ogg", 23.0, -21, dur=3.0, fade_in=0.3, fade_out=0.3, loop=True)
    fx.add(enemy + "herald_presence_loop_01.ogg", 23.2, -24, dur=2.8, fade_in=0.5, fade_out=0.3, loop=True)
    fx.add(boss + "geyser_crack_01.ogg", 24.35, -11, filters=pitch(-4), fade_out=0.5)
    fx.add(amb + "l4_artillery_01.ogg", 24.45, -14, filters=pitch(-3, lowpass=1200), fade_out=0.6, dur=1.8)
    fx.add(enemy + "herald_cable_attach_01.ogg", 24.6, -22, fade_out=0.3)
    # s06: the charge, the burst at 26.95, the body in the sand.
    for i in range(5):
        fx.add(sand, 26.02 + i * 0.18, -17 + i, filters=pitch(-2), pan=-0.6 + i * 0.15)
    fx.add(enemy + "claw_snarl_01.ogg", 26.1, -15, dur=0.85, fade_out=0.2)
    fx.add(enemy + "pouncer_bottle_burst_01.ogg", 26.95, -7)
    fx.add(enemy + "brute_tank_blast_01.ogg", 26.95, -10, dur=1.4, fade_out=0.6)
    fx.add(enemy + "pouncer_yelp_01.ogg", 27.0, -17)
    fx.add("sfx/combat/sfx_combat_impact_dirt_02.ogg", 27.25, -13, filters=pitch(-6))
    fx.add("sfx/player/sfx_player_land_soft_01.ogg", 27.3, -12, filters=pitch(-5))
    # s07, the bed: breathing, the lamp, the glove, the needle going in at 31.5.
    fx.add(amb + "l4_floodlight_hum_loop_01.ogg", 28.5, -24, dur=3.5, filters=pitch(3), fade_in=0.05,
           fade_out=0.3, loop=True)
    breathe(28.6, 32.0, -20, 1.75)
    fx.add(amb + "l3_tarp_flap_01.ogg", 29.7, -28, filters=pitch(7, highpass=1500), dur=0.5, fade_out=0.2)
    fx.add("sfx/weapons/sfx_weapon_dry_fire_01.ogg", 31.5, -17, filters=pitch(9, highpass=2000))
    fx.add("sfx/combat/sfx_combat_hit_body_02.ogg", 31.55, -19, filters=pitch(8, lowpass=4000), dur=0.35,
           fade_out=0.15)
    # s08a: the Amber climbs (32.35-34.1), stops dead, turns red at 34.6; heartbeats as the veins turn.
    fx.add(world + "world_vent_hiss_rise_01.ogg", 32.35, -21, dur=1.75, filters=pitch(-12, lowpass=1500),
           fade_in=1.0, fade_out=0.05)
    for i, at in enumerate([32.5, 33.25, 33.85]):
        fx.add(heart, at, -20 + 2 * i, filters=pitch(-3))
    fx.add("sfx/abilities/sfx_rage_activate_01.ogg", 34.6, -16, filters=pitch(-7, lowpass=1800), dur=1.0,
           fade_out=0.5)
    fx.add(heart, 34.85, -9, filters=pitch(-4))
    fx.add("sfx/combat/sfx_combat_melee_hit_01.ogg", 34.86, -20, filters=pitch(-8, lowpass=900))
    fx.add(heart, 35.55, -9, filters=pitch(-4))
    # s08b: the great heart, two huge beats.
    for at in [36.1, 37.6]:
        fx.add(heart, at, -8, filters=pitch(-12))
        fx.add(amb + "l5_piston_thud_01.ogg", at, -10, filters=pitch(-7, lowpass=700), fade_out=0.5)
    fx.add(boss + "intro_wake_01.ogg", 37.7, -20, dur=1.5, fade_in=0.3, fade_out=0.5)
    # s09a: the leg heaves up off the roofs.
    fx.add(amb + "wreck_groan_01.ogg", 39.0, -12, filters=pitch(-7), fade_in=0.3, fade_out=0.4, dur=2.6)
    fx.add(amb + "l5_cable_creak_02.ogg", 39.4, -15, filters=pitch(-9), fade_out=0.4)
    fx.add(boss + "slag_flood_loop_01.ogg", 39.0, -18, dur=2.6, filters="lowpass=f=400", fade_in=1.0,
           fade_out=0.3)
    # s09b: it drops; the foot lands at 42.5 and the town comes down.
    fx.add(boss + "arm_sweep_whoosh_01.ogg", 41.75, -13, filters=pitch(-9), fade_in=0.4)
    fx.add(boss + "slam_impact_01.ogg", 42.5, -5, filters=pitch(-5))
    fx.add(enemy + "brute_stomp_land_01.ogg", 42.5, -7, filters=pitch(-7))
    fx.add(boss + "core_crash_01.ogg", 42.55, -9, dur=2.2, fade_out=0.6)
    fx.add(world + "world_barricade_break_01.ogg", 42.65, -12, filters=pitch(-3))
    fx.add(world + "break_wood_crate_01.ogg", 42.85, -14, filters=pitch(-5))
    fx.add(world + "break_junk_02.ogg", 43.15, -15, filters=pitch(-4))
    fx.add(world + "break_metal_drum_01.ogg", 43.35, -16, filters=pitch(-3))
    # s09c: the body falls; rumble into black.
    fx.add(boss + "core_crash_01.ogg", 44.1, -10, filters=pitch(-10, lowpass=500), dur=1.8, fade_out=0.5)
    fx.add(amb + "wreck_groan_01.ogg", 44.0, -16, filters=pitch(-9), dur=1.8, fade_out=0.5)
    # s10: the sign slams at 46.45, thuds again, its arc spits.
    fx.add(boss + "slam_impact_02.ogg", 46.45, -8, filters=pitch(-4), dur=1.4, fade_out=0.6)
    fx.add("sfx/ui/sfx_ui_name_slam_01.ogg", 46.45, -8)
    fx.add("sfx/ui/sfx_ui_name_slam_02.ogg", 46.79, -15, filters=pitch(-4))
    fx.add(boss + "cable_cut_01.ogg", 46.62, -19, filters=pitch(5, highpass=1500), dur=0.5, fade_out=0.15)
    # s11: the storm, the charge running down the cable, thunder at 49.35 and 52.2, the Jackal's head.
    fx.add(amb + "l4_wind_loop_01.ogg", 48.0, -19, dur=9.6, fade_in=0.4, fade_out=0.2, loop=True)
    fx.add(amb + "l4_radio_static_02.ogg", 48.0, -25, dur=8.6, filters="highpass=f=1200", fade_in=0.3,
           fade_out=0.5, loop=True)
    for i in range(8):
        fx.add(enemy + "herald_cable_attach_02.ogg", 48.2 + i * 1.07, -25 + i % 3, filters=pitch(4 - i % 3),
               dur=0.7, fade_out=0.3, pan=0.4 if i % 2 else -0.4)
    for at in [49.35, 52.2]:
        fx.add(boss + "geyser_crack_01.ogg", at, -14, filters=pitch(-6), fade_out=0.5)
        fx.add(amb + "l4_artillery_01.ogg", at + 0.1, -17, filters=pitch(-5, lowpass=900), dur=1.8, fade_out=0.6)
    fx.add(enemy + "claw_snarl_03.ogg", 49.7, -18, pan=0.3)
    fx.add(heart, 56.6, -9, filters=pitch(-9))
    # s13: every head snaps to the lens.
    for i, at in enumerate([58.02, 58.10, 58.15, 58.20, 58.26]):
        fx.add("sfx/weapons/sfx_weapon_dry_fire_02.ogg", at, -19 + i % 2, filters=pitch(-5 - i % 3),
               pan=-0.6 + i * 0.3)
    fx.add(amb + "l1_wind_loop_01.ogg", 57.5, -24, dur=5.1, fade_in=0.2, fade_out=0.2)
    fx.add(enemy + "claw_snarl_01.ogg", 58.3, -16, filters=pitch(-4))
    fx.add(enemy + "claw_presence_loop_01.ogg", 58.4, -22, dur=1.1, fade_out=0.3)
    # s14: up off the sand, the pack running in, black, eyes, the gun.
    fx.add("sfx/player/sfx_player_land_soft_02.ogg", 59.7, -15, filters=pitch(-4))
    fx.add(sand, 60.2, -16, filters=pitch(-6))
    breathe(59.5, 61.1, -21)
    for i in range(14):
        fx.add(sand, 60.1 + i * 0.18, -27 + i * 0.9, filters=pitch(-3 - i % 3), pan=0.6 if i % 2 else -0.6)
    fx.add(enemy + "claw_snarl_02.ogg", 61.95, -15, dur=0.9, fade_out=0.2)
    fx.add(heart, 62.7, -9, filters=pitch(-3))
    fx.add("sfx/weapons/sfx_weapon_reload_pistol_01.ogg", 63.45, -10, dur=1.2, fade_out=0.2)
    fx.add("sfx/weapons/sfx_weapon_mode_switch_01.ogg", 63.55, -12)
    fx.add(enemy + "claw_snarl_03.ogg", 64.1, -17, dur=0.85, fade_out=0.3)
    return fx.data


def keep_under(fx: np.ndarray, lines: list[tuple[float, np.ndarray]]) -> np.ndarray:
    """Turns the effects down over any line they would bury."""
    out = fx.copy()
    for start, voice in lines:
        a, b = int(start * SR), int(start * SR) + len(voice)
        over = db(out[a:b]) - (db(voice) - SFX_UNDER_DB)
        if over > 0:
            before, after = a - int(0.1 * SR), b + int(0.15 * SR)
            ramp = np.ones(after - before)
            ramp[:a - before] = np.linspace(0, 1, a - before)
            ramp[-(after - b):] = np.linspace(1, 0, after - b)
            out[before:after] *= (10 ** (-over * ramp / 20)).astype(np.float32)[:, None]
    return out


def limit(data: np.ndarray, ceiling: float = -1.5) -> np.ndarray:
    """A soft knee for stray peaks, so the encoder never clips."""
    top = gain(ceiling)
    knee = top * 0.7
    size = np.abs(data)
    soft = knee + (top - knee) * np.tanh((size - knee) / (top - knee))
    return np.where(size > knee, np.sign(data) * soft, data).astype(np.float32)


def write(path: Path, data: np.ndarray) -> None:
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(SR), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", str(path)], input=data.astype(np.float32).tobytes(), check=True)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--full", help="also write voice + music + effects to this file")
    args = parser.parse_args()
    lines = voice_lines()
    assert len(lines) == 15, "expected the film's 15 lines, found %d" % len(lines)
    music = limit(ride(music_bed(), lines))
    fx = limit(keep_under(effects(), lines))
    write(HERE / "opening_music.ogg", music)
    write(HERE / "opening_sfx.ogg", fx)
    print("| line | at | voice dB | music dB | music under | effects under |")
    print("|---|---|---|---|---|---|")
    for i, (start, voice) in enumerate(lines):
        a, b = int(start * SR), int(start * SR) + len(voice)
        v, m, f = db(voice), db(music[a:b]), db(fx[a:b])
        print("| %d | %.1f | %.1f | %.1f | %.1f | %.1f |" % (i + 1, start, v, m, v - m, v - f))
    if args.full:
        full = music + fx
        for start, voice in lines:
            a = int(start * SR)
            full[a:a + len(voice)] += voice[:len(full) - a]
        write(Path(args.full), limit(full, -1.0))


if __name__ == "__main__":
    main()
