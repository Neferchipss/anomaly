#!/usr/bin/env node
// Machine check: is this machine ready to run its workers? Read-only; changes nothing.
//   node scripts/doctor.mjs --machine fury      checks everything FURY's workers need (swarm/agents.json)
//   node scripts/doctor.mjs --machine nefer --skip-blender-addons
// Exit code 0 = ready, 1 = something to fix (each ✗ line says how).
import { readFileSync, existsSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { roster } from './roster.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const tools = JSON.parse(readFileSync(join(root, 'swarm/tools.json'), 'utf8')).tools;
const runner = JSON.parse(readFileSync(join(root, 'swarm/runner.json'), 'utf8'));
const arg = (k) => { const i = process.argv.indexOf(`--${k}`); return i > 0 ? process.argv[i + 1] : null; };
const MACHINE = arg('machine');
if (!MACHINE || !roster.machines[MACHINE]) { console.error(`usage: doctor.mjs --machine <${Object.keys(roster.machines).join('|')}>`); process.exit(2); }
const workers = roster.workers.filter((w) => w.machine === MACHINE);
const kinds = new Set(workers.map((w) => w.kind));
const isOrchestratorMachine = roster.orchestrator?.machine === MACHINE;
if (isOrchestratorMachine) kinds.add(roster.orchestrator.kind);

const IS_WIN = process.platform === 'win32';
function sh(cmd, args, timeout = 60_000) {
  try {
    const out = IS_WIN
      ? execFileSync(process.env.ComSpec || 'cmd.exe', ['/d', '/s', '/c', '"' + [cmd, ...args].join(' ') + '"'], { encoding: 'utf8', timeout, stdio: ['ignore', 'pipe', 'pipe'], windowsVerbatimArguments: true })
      : execFileSync(cmd, args, { encoding: 'utf8', timeout, stdio: ['ignore', 'pipe', 'pipe'] });
    return { ok: true, out: out.trim() };
  } catch (e) { return { ok: false, out: String(e.stdout || '') + String(e.stderr || e.message) }; }
}

const results = [];
const check = (name, ok, detail, fix) => results.push({ name, ok, detail, fix });
const fixOf = (t) => tools[t]?.winget || tools[t]?.install || '';

// ---------- programs ----------
const ver = (cmd, args, re) => { const r = sh(cmd, args); return r.ok ? (re ? re.exec(r.out)?.[1] || r.out.split('\n')[0] : r.out.split('\n')[0]) : null; };
const node = process.versions.node;
check('Node.js', Number(node.split('.')[0]) >= 20, `v${node}`, fixOf('node'));
const gitV = ver('git', ['--version']);
check('Git', Boolean(gitV), gitV || 'missing', fixOf('git'));
const lfs = ver('git', ['lfs', 'version']);
check('Git LFS', Boolean(lfs), lfs || 'missing', 'git lfs install');
const ghAuth = sh('gh', ['auth', 'status']);
check('GitHub CLI logged in', ghAuth.ok, ghAuth.ok ? (/account\s+(\S+)/i.exec(ghAuth.out)?.[1] || /as\s+(\S+)/i.exec(ghAuth.out)?.[1] || 'yes') : 'not logged in', 'gh auth login --with-token  (the machine\'s fine-grained token: kb/guides/worker-setup-windows.md step 2)');
const godot = ver('godot', ['--version']);
const wantGodot = (tools.godot?.version || '').replace('-stable', '');
check(`Godot ${wantGodot}`, Boolean(godot) && godot.startsWith(wantGodot), godot || 'not on PATH as "godot"', tools.godot?.winget);
const blender = ver('blender', ['--version'], /Blender\s+([\d.]+)/);
check('Blender 5.1.x', Boolean(blender) && blender.startsWith('5.1'), blender || 'not on PATH as "blender"', tools.blender?.winget);
const ff = ver('ffmpeg', ['-version'], /ffmpeg version (\S+)/);
check('ffmpeg', Boolean(ff), ff || 'missing', fixOf('ffmpeg'));
const py = sh('python', ['-c', '"import numpy, scipy, cv2, shapely, yaml; print(\'ok\')"']);
check('Python libraries', py.ok && py.out.includes('ok'), py.ok ? 'numpy scipy opencv shapely yaml' : 'missing', tools['python-libs']?.install);
const mcp = sh('blender-mcp', ['--help'], 20_000);
check('Blender MCP server', mcp.ok, mcp.ok ? 'installed' : 'missing', tools['blender-mcp']?.install);

// ---------- agent CLIs and the models each worker needs ----------
if (kinds.has('claude')) {
  const c = ver('claude', ['--version']);
  check('Claude Code', Boolean(c), c || 'missing', tools['claude-code']?.install);
}
if (kinds.has('gemini')) {
  const models = sh('agy', ['models'], 90_000);
  check('Antigravity CLI (agy)', models.ok, models.ok ? 'logged in' : 'missing or not logged in', tools.antigravity?.install);
  for (const w of workers.filter((x) => x.kind === 'gemini')) {
    const id = (runner.models?.[w.model] || []).find((a) => !a.startsWith('-'));
    const listed = models.ok && id && models.out.split('\n').some((l) => l.split('\t')[0].trim() === id);
    check(`${w.id}: model ${w.model} available`, Boolean(listed), id ? (listed ? id : `${id} not offered to this account`) : 'no model id in runner.json',
      `this account can't use ${w.model}: change ${w.id}'s model in swarm/agents.json to one \`agy models\` lists`);
  }
  const usage = sh('agy', ['usage'], 60_000);
  if (usage.ok) {
    const five = usage.out.split('\n').find((l) => /Gemini Models\tFive Hour/i.test(l));
    check('Antigravity usage left', true, five ? five.split('\t').slice(2).join(' resets ') : 'unknown', '');
  }
}

// ---------- machine extras ----------
for (const t of roster.machines[MACHINE].extra_tools || []) {
  if (t === 'rigging') {
    const home = process.env.USERPROFILE || process.env.HOME || '';
    const ok = existsSync(join(home, 'tools', 'UniRig')) && existsSync(join(home, 'tools', 'SkinTokens'));
    check('Rigging tools (UniRig + SkinTokens)', ok, ok ? 'found in ~/tools' : 'not found in ~/tools', tools.rigging?.where);
  }
}

// ---------- Blender add-ons ----------
if (blender && !process.argv.includes('--skip-blender-addons')) {
  const expr = 'import addon_utils,bpy;' +
    'names=[m.__name__ for m in addon_utils.modules() if addon_utils.check(m.__name__)[1]];' +
    'names+=list(bpy.context.preferences.addons.keys());print("ADDONS:"+"|".join(sorted(set(names))))';
  // a script file, not --python-expr: cmd.exe quoting breaks the expression's own quotes
  const pyFile = join(tmpdir(), 'swarm-doctor-addons.py');
  writeFileSync(pyFile, expr.replace(/;/g, '\n'));
  const r = sh('blender', ['-b', '--python', `"${pyFile}"`], 120_000);
  const line = /ADDONS:(.*)/.exec(r.out)?.[1] || '';
  const have = (re) => line.split('|').some((n) => re.test(n));
  for (const [name, re] of [['LoopTools', /looptools/i], ['QRemeshify', /qremeshify/i], ['Node Wrangler', /node_wrangler/i], ['Rigify', /rigify/i], ['Blender Lab MCP add-on', /mcp/i]]) {
    check(`Blender add-on: ${name}`, have(re), have(re) ? 'enabled' : 'not enabled', 'enable it in Blender → Edit → Preferences (swarm/tools.json → blender_addons)');
  }
}

// ---------- the repo ----------
const remote = sh('git', ['-C', root, 'remote', 'get-url', 'origin']);
check('Repo cloned with origin', remote.ok, remote.ok ? remote.out : 'no origin remote', 'gh repo clone <owner>/<repo>  (kb/guides/worker-setup-windows.md step 3)');

// ---------- report ----------
const bad = results.filter((r) => !r.ok);
console.log(`\nMachine ${MACHINE}: ${workers.map((w) => `${w.id} (${w.model})`).join(', ')}${isOrchestratorMachine ? ' + orchestrator' : ''}\n`);
for (const r of results) console.log(`${r.ok ? '✓' : '✗'} ${r.name.padEnd(38)} ${r.detail}${!r.ok && r.fix ? `\n    fix: ${r.fix}` : ''}`);
console.log(bad.length ? `\n${bad.length} thing(s) to fix before starting workers.` : '\nReady. Start each worker with: node scripts/worker.mjs --worker <id> --dry');
process.exit(bad.length ? 1 : 0);
