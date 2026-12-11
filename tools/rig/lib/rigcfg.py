"""Character config for the rig pipeline (tools/rig/).

Works in plain Python and inside Blender (`blender -b ... --python step.py -- <config.json> [step args]`).
A config is one JSON file per character (tools/rig/characters/<name>.json). Paths in it are relative to the
repo root unless absolute. Machine paths (Blender, UniRig, SkinTokens) never live in a character config:
they come from environment variables, or from a machine file given with RIG_MACHINE (see machine.example.json).
"""
import json, os, sys

RIG_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))      # tools/rig
REPO = os.path.dirname(os.path.dirname(RIG_DIR))                            # repo root


def script_args():
    """Arguments after `--` (Blender) or after the script name (plain Python)."""
    if '--' in sys.argv:
        return sys.argv[sys.argv.index('--') + 1:]
    return sys.argv[1:]


class Cfg(dict):
    """The character config plus helpers. cfg['name'], cfg.work('file'), cfg.repo_path('a/b'), cfg.machine('blender')."""

    def __init__(self, path):
        with open(path, encoding='utf-8') as f:
            super().__init__(json.load(f))
        self.path = os.path.abspath(path)
        self.dir = os.path.dirname(self.path)
        w = self.get('work_dir') or f".swarm/rig/{self['name']}"
        self.work_dir = self.repo_path(w)
        os.makedirs(self.work_dir, exist_ok=True)

    def repo_path(self, p):
        if p is None:
            return None
        p = os.path.expandvars(os.path.expanduser(p))
        return os.path.normpath(p if os.path.isabs(p) else os.path.join(REPO, p))

    def local_path(self, p):
        """A path relative to the config file (actions module, hooks, layout)."""
        return os.path.normpath(p if os.path.isabs(p) else os.path.join(self.dir, p))

    def work(self, *parts):
        return os.path.join(self.work_dir, *parts)

    def blend(self, stage):
        """Each step saves its own .blend in the work dir, so a step can be re-run from the one before it."""
        return self.work(f"{self['name']}_{stage}.blend")

    def sub(self, key, default=None):
        """Nested lookup: cfg.sub('skin.limit', 4)."""
        cur = self
        for k in key.split('.'):
            if not isinstance(cur, dict) or k not in cur:
                return default
            cur = cur[k]
        return cur

    def machine(self, key):
        return machine(key)

    # ---- sculpt parts: configs name parts by the sculpt object's name; steps use the indices in parts.json
    def part_names(self):
        p = self.work('parts.json')
        return json.load(open(p)) if os.path.exists(p) else []

    def part_ids(self, names):
        """Sculpt object names -> part indices (unknown names are reported, not fatal)."""
        pn = self.part_names()
        out = set()
        for n in names or []:
            if n in pn:
                out.add(pn.index(n))
            else:
                print(f"[rigcfg] part '{n}' is not in parts.json; ignored")
        return out


def load(path=None):
    if path is None:
        a = script_args()
        if not a:
            sys.exit("usage: ... -- <character.json> [args]")
        path = a[0]
    return Cfg(path)


_MACHINE_ENV = {
    'blender': 'RIG_BLENDER',
    'unirig': 'RIG_UNIRIG',            # UniRig checkout with its .venv
    'skintokens': 'RIG_SKINTOKENS',    # SkinTokens checkout with its .venv
    'ffmpeg': 'RIG_FFMPEG',
}


def machine(key):
    """A machine path: env var first, then the JSON file named by RIG_MACHINE (default ~/rig-machine.json), then a plain default."""
    env = _MACHINE_ENV.get(key)
    if env and os.environ.get(env):
        return os.environ[env]
    # RIG_MACHINE, else ~/rig-machine.json (workers started before RIG_MACHINE was set still find it)
    mf = os.environ.get('RIG_MACHINE') or os.path.join(os.path.expanduser('~'), 'rig-machine.json')
    if mf and os.path.exists(mf):
        m = json.load(open(mf))
        if m.get(key):
            return m[key]
    return {'blender': 'blender', 'ffmpeg': 'ffmpeg'}.get(key)


def venv_python(tool_dir):
    for rel in (('.venv', 'Scripts', 'python.exe'), ('.venv', 'bin', 'python')):
        p = os.path.join(tool_dir, *rel)
        if os.path.exists(p):
            return p
    sys.exit(f"no .venv python under {tool_dir}")
