#!/usr/bin/env node
// Windows release build: exports build/windows/DEADPUMP.exe and zips it to build/DEADPUMP-windows.zip.
//   node game/tools/export_windows.mjs
//   node game/tools/export_windows.mjs --smoke   then smoke-test the exe (game/tools/smoke_windows.mjs): title, then Level 1 for ~10 s; prints PASS or FAIL, exit 0 or 1
// Needs Godot (GODOT_BIN, else PATH, else C:\Tools\Godot) and its export templates. Never downloads anything.
import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { delimiter, dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const game = join(root, 'game');
const build = join(root, 'build');
const outDir = join(build, 'windows');
const exe = join(outDir, 'DEADPUMP.exe');
const zip = join(build, 'DEADPUMP-windows.zip');

function die(msg) { console.error(`export_windows: ${msg}`); process.exit(1); }

// Same lookup as scripts/agent-tools.mjs: GODOT_BIN (file or folder) or C:\Tools\Godot, and godot_console on Windows.
const bin = process.env.GODOT_BIN;
const runs = (cmd) => spawnSync(cmd, ['--version'], { encoding: 'utf8' }).status === 0;
if (bin || !runs('godot')) {
  const dir = bin ? (/\.exe$/i.test(bin) ? dirname(bin) : bin) : 'C:\\Tools\\Godot';
  if (existsSync(dir)) {
    const key = Object.keys(process.env).find((k) => k.toUpperCase() === 'PATH') || 'PATH';
    process.env[key] = `${dir}${delimiter}${process.env[key] || ''}`;
  }
}
const godot = process.platform === 'win32' && runs('godot_console') ? 'godot_console' : 'godot';

const versionOut = spawnSync(godot, ['--version'], { encoding: 'utf8' });
// "4.6.2.stable.official.71f334935" -> templates folder "4.6.2.stable" (".mono" for .NET builds)
const version = /^\d+\.\d+(\.\d+)?\.[a-z]+\d*(\.mono)?/.exec(versionOut.stdout?.trim() || '')?.[0];
if (!version) die('Godot not found: put it on PATH, in C:\\Tools\\Godot, or set GODOT_BIN.');

const dataDir = process.platform === 'win32' ? join(process.env.APPDATA || '', 'Godot')
  : process.platform === 'darwin' ? join(homedir(), 'Library/Application Support/Godot')
    : join(process.env.XDG_DATA_HOME || join(homedir(), '.local/share'), 'godot');
const templates = join(dataDir, 'export_templates', version);
if (!existsSync(join(templates, 'windows_release_x86_64.exe'))) {
  die(`export templates missing: install Godot ${version} export templates into ${templates} (Godot editor > Editor > Manage Export Templates).`);
}

rmSync(outDir, { recursive: true, force: true }); // a failed export must not leave last build's exe behind
rmSync(zip, { force: true });
mkdirSync(outDir, { recursive: true });
writeFileSync(join(build, '.gitignore'), '*\n'); // the whole build folder ignores itself

function runGodot(args) {
  console.log(`> godot --headless --path game ${args.join(' ')}`);
  return spawnSync(godot, ['--headless', '--path', game, ...args], { stdio: 'inherit', timeout: 600_000 });
}
runGodot(['--import']); // a fresh checkout has no imported assets yet
const res = runGodot(['--export-release', 'Windows Desktop']);
if (res.status !== 0 || !existsSync(exe)) die(`export failed (exit ${res.status}); see Godot's output above.`);

// The player guide ships next to the exe. Godot exports only resources, so copy it by hand.
const guide = join(game, 'HOW-TO-PLAY.md');
if (!existsSync(guide)) die('game/HOW-TO-PLAY.md is missing; the zip must ship the player guide.');
copyFileSync(guide, join(outDir, 'HOW-TO-PLAY.md'));

// Windows ships bsdtar, which writes zip files; name it by path so Git Bash's GNU tar isn't picked up.
const zipped = process.platform === 'win32'
  ? spawnSync(join(process.env.SystemRoot || 'C:\\Windows', 'System32', 'tar.exe'), ['-a', '-c', '-f', zip, '-C', outDir, ...readdirSync(outDir)], { stdio: 'inherit' })
  : spawnSync('zip', ['-r', zip, '.'], { cwd: outDir, stdio: 'inherit' });
if (zipped.status !== 0 || !existsSync(zip)) die('could not zip build/windows/.');

const size = (f) => `${(statSync(f).size / 1048576).toFixed(1)} MB`;
console.log('\nbuild/windows/');
for (const f of readdirSync(outDir)) console.log(`  ${f}  ${size(join(outDir, f))}`);
console.log(`build/DEADPUMP-windows.zip  ${size(zip)}`);

if (process.argv.includes('--smoke')) {
  console.log('\nsmoke test of build/windows/DEADPUMP.exe');
  const { smoke } = await import('./smoke_windows.mjs');
  process.exit(await smoke());
}
