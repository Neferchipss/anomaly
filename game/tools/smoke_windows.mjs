#!/usr/bin/env node
// Smoke test of the exported Windows game: runs build/windows/DEADPUMP.exe -- --smoke (the Tune autoload then loads res://core/smoke_boot.tscn),
// which loads the title, then starts Level 1 for ~10 s. Fails on ERROR / SCRIPT ERROR / "Failed to load" /
// "Cannot open file" in the log, a crash, or a run past 60 s. Prints one line per step, then PASS or FAIL (exit 0 / 1).
//   node game/tools/export_windows.mjs --smoke    export, then smoke-test
//   node game/tools/smoke_windows.mjs             smoke-test the existing build/windows/DEADPUMP.exe
// Never downloads anything. Fails with a message when build/windows/DEADPUMP.exe is missing.
import { spawn } from 'node:child_process';
import { createWriteStream, existsSync, mkdirSync, readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const exe = join(root, 'build', 'windows', 'DEADPUMP.exe');
const logFile = join(root, 'build', 'smoke.log');
const LIMIT_MS = 60_000;
const BAD = [/ERROR/, /Failed to load/, /Cannot open file/]; // "SCRIPT ERROR" contains ERROR
const STEPS = [['title', 'boots to the title'], ['level1', 'starts Level 1 and runs ~10 s']];

export function smoke() {
  return new Promise((done) => {
    if (!existsSync(exe)) { console.log('smoke: build/windows/DEADPUMP.exe missing: run node game/tools/export_windows.mjs first.'); return done(1); }
    mkdirSync(dirname(logFile), { recursive: true });
    const out = createWriteStream(logFile);
    const child = spawn(exe, ['--resolution', '640x360', '--', '--smoke'], { stdio: ['ignore', 'pipe', 'pipe'] });
    child.stdout.pipe(out, { end: false });
    child.stderr.pipe(out, { end: false });
    let timedOut = false;
    const timer = setTimeout(() => { timedOut = true; child.kill(); }, LIMIT_MS);
    child.on('error', (e) => { clearTimeout(timer); console.log(`smoke: could not start DEADPUMP.exe: ${e.message}`); done(1); });
    child.on('close', (code) => {
      clearTimeout(timer);
      out.end(() => {
        const log = readFileSync(logFile, 'utf8');
        let ok = true;
        for (const [id, label] of STEPS) {
          const pass = log.includes(`SMOKE step ${id} ok`);
          console.log(`  ${pass ? 'ok  ' : 'FAIL'} ${label}`);
          ok &&= pass;
        }
        const bad = log.split(/\r?\n/).filter((l) => BAD.some((re) => re.test(l)));
        if (bad.length) { console.log(`  FAIL log has ${bad.length} error line(s):`); bad.slice(0, 10).forEach((l) => console.log(`       ${l}`)); ok = false; }
        if (timedOut) { console.log(`  FAIL ran past ${LIMIT_MS / 1000} s`); ok = false; }
        else if (code !== 0) { console.log(`  FAIL exit code ${code} (crash?)`); ok = false; }
        console.log(`  log: build/smoke.log\n${ok ? 'PASS' : 'FAIL'}`);
        done(ok ? 0 : 1);
      });
    });
  });
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) process.exit(await smoke());
