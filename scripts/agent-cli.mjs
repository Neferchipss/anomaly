// Shared helpers for launching agent CLIs (Claude Code, Antigravity) from worker.mjs and orchestrator.mjs.
import { spawn, execFileSync } from 'node:child_process';

const MIN = 60_000;
export const IS_WIN = process.platform === 'win32';

// quote one argument for cmd.exe
export const qWin = (a) => (/[\s"&|<>^()%!*]/.test(a) ? `"${a.replace(/"/g, '\\"')}"` : a);

// start a CLI; on Windows through cmd.exe so .cmd shims (npm-installed CLIs) resolve
export function spawnCli(command, args, { cwd, env, stdin, timeoutMs, onData } = {}) {
  return new Promise((resolve) => {
    const child = IS_WIN
      ? spawn(process.env.ComSpec || 'cmd.exe', ['/d', '/s', '/c', [command, ...args].map(qWin).join(' ')], { cwd, env, windowsVerbatimArguments: true })
      : spawn(command, args, { cwd, env });
    let out = '';
    const take = (b) => { const s = b.toString(); out += s; if (out.length > 200_000) out = out.slice(-100_000); onData?.(s); };
    child.stdout.on('data', take); child.stderr.on('data', take);
    if (stdin != null) child.stdin.write(stdin);
    child.stdin.end();
    const timer = timeoutMs ? setTimeout(() => {
      onData?.(`\n# timeout after ${Math.round(timeoutMs / MIN)} min\n`);
      if (IS_WIN) { try { execFileSync('taskkill', ['/pid', String(child.pid), '/T', '/F'], { stdio: 'ignore' }); } catch { /* gone */ } } else child.kill('SIGTERM');
    }, timeoutMs) : null;
    child.on('close', (code) => { if (timer) clearTimeout(timer); resolve({ code, out }); });
    child.on('error', (e) => { if (timer) clearTimeout(timer); resolve({ code: -1, out: String(e) }); });
  });
}

// Subscription limits come in windows; the message usually says when it resets.
// "resets at 3pm", "resets 3:30 PM", "try again in 2 hours", "in 45 minutes" → epoch ms; null if none found.
export function parseReset(text) {
  const t = String(text).slice(-4000);
  const rel = /(?:in|after)\s+(\d+(?:\.\d+)?)\s*(hours?|hrs?|h|minutes?|mins?|m)\b/i.exec(t);
  if (rel) return Date.now() + Number(rel[1]) * (/^h/i.test(rel[2]) ? 60 : 1) * MIN;
  const abs = /resets?\s*(?:at)?\s*(\d{1,2})(?::(\d{2}))?\s*(am|pm)?/i.exec(t);
  if (abs) {
    let h = Number(abs[1]) % 12 + (/pm/i.test(abs[3] || '') ? 12 : 0);
    if (!abs[3] && Number(abs[1]) > 12) h = Number(abs[1]);
    const d = new Date(); d.setHours(h, Number(abs[2] || 0), 0, 0);
    if (d <= new Date()) d.setDate(d.getDate() + 1);
    return d.getTime() + 2 * MIN;
  }
  return null;
}

// Which model served a request, from the CLI's own JSON (one object, or NDJSON like agy's stream-json).
export function collectModelIds(x, out = new Set()) {
  if (!x || typeof x !== 'object') return out;
  for (const [k, v] of Object.entries(x)) {
    if (/^(modelUsage|models)$/i.test(k) && v && typeof v === 'object' && !Array.isArray(v)) Object.keys(v).forEach((id) => out.add(id));
    if (/^model$/i.test(k) && typeof v === 'string') out.add(v);
    collectModelIds(v, out);
  }
  return out;
}
export function parseModelIds(text) {
  const docs = [];
  try { docs.push(JSON.parse(text.slice(text.indexOf('{'), text.lastIndexOf('}') + 1))); } catch {
    for (const line of String(text).split(/\r?\n/)) { const l = line.trim(); if (l.startsWith('{')) { try { docs.push(JSON.parse(l)); } catch { /* partial */ } } }
  }
  const ids = new Set();
  for (const d of docs) collectModelIds(d, ids);
  return { ids: [...ids], note: docs.length ? '' : 'CLI did not return JSON' };
}
