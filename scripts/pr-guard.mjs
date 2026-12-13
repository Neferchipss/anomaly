#!/usr/bin/env node
// PR guard: the "can't, not mustn't" check from swarm/GROWTH.md S3. Runs as the `guard` status check.
// Fails a PR that touches files outside its task's scope, touches protected files without `guard:ok`,
// or lacks the Proof image / Learned line. A changed or deleted existing test only warns: merge-pr.mjs waits for guard:ok.
//
// In CI (.github/workflows/guard.yml): reads the PR from GITHUB_EVENT_PATH, the linked issue via the API.
// Locally:  node scripts/pr-guard.mjs --files "A game/enemies/x.gd,M swarm/PROTOCOL.md" --labels "lane:enemies,type:feature" \
//             --body-file pr.md [--pr-labels guard:ok] [--title "D-001 Ballot: ..."]
import { readFileSync, appendFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { dirname, join } from 'node:path';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const lanes = JSON.parse(readFileSync(join(root, 'swarm/lanes.json'), 'utf8')).lanes;
const arg = (k) => { const i = process.argv.indexOf(`--${k}`); return i > 0 ? process.argv[i + 1] : null; };

// Always allowed: the learning loop (kb/), credits, the PR's own lane file, and the task's proof-shot spec
// (agent-tools capture reads game/tools/shots/task-<n>.json; it records how the Proof image was made).
const ALWAYS = ['kb/**', 'CREDITS.md', 'game/CREDITS.md', 'game/tools/shots/task-*.json'];
// GROWTH S3: never changed by an ordinary task.
const PROTECTED = [
  'swarm/PROTOCOL.md', 'swarm/GROWTH.md', 'swarm/COUNCIL.md', 'swarm/ORCHESTRATOR.md', 'swarm/agents.json', 'swarm/runner.json',
  'scripts/**', '.github/**', '.claude/skills/quality-gate/**', 'design/VISION.md', 'CLAUDE.md', 'GEMINI.md',
];

const globRe = (g) => new RegExp('^' + g.replace(/[.+^${}()|[\]\\]/g, '\\$&').replace(/\*\*\/?/g, '\u0000').replace(/\*/g, '[^/]*').replace(/\u0000/g, '.*') + '$');
// a Touches entry ending in '/' means everything under that folder (2026-12-11: 'game/art/' rejected game/art/env/...)
const matches = (path, globs) => globs.some((g) => globRe(g.endsWith('/') ? `${g}**` : g).test(path));
const section = (body, name) => {
  const m = new RegExp(`###\\s*${name}[ \\t]*\\n([\\s\\S]*?)(?=\\n###|$)`, 'i').exec((body || '').replace(/\r\n/g, '\n'));
  return m ? m[1].replace(/<!--[\s\S]*?-->/g, '').trim() : '';
};

async function gather() {
  if (!process.env.GITHUB_EVENT_PATH) {
    return {
      files: (arg('files') || '').split(',').filter(Boolean).map((s) => { const [st, ...p] = s.trim().split(' '); return { status: st, path: p.join(' ') }; }),
      issueLabels: (arg('labels') || '').split(',').filter(Boolean),
      prLabels: (arg('pr-labels') || '').split(',').filter(Boolean),
      body: arg('body-file') ? readFileSync(arg('body-file'), 'utf8') : '',
      issueTitle: arg('title') || '', issueBody: arg('issue-body') || '',
    };
  }
  const ev = JSON.parse(readFileSync(process.env.GITHUB_EVENT_PATH, 'utf8'));
  const pr = ev.pull_request;
  const base = pr.base.sha, head = pr.head.sha;
  const out = execFileSync('git', ['diff', '--name-status', '--no-renames', `${base}...${head}`], { encoding: 'utf8' });
  const files = out.trim().split('\n').filter(Boolean).map((l) => { const [status, ...p] = l.split('\t'); return { status: status[0], path: p.join('\t') }; });
  const n = /(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?)\s+#(\d+)/i.exec(pr.body || '')?.[1];
  let issue = null;
  if (n) {
    // the API sometimes fails once (tonight: "No linked task" on PRs that had one); retry before giving up
    for (let i = 1; i <= 4 && !issue; i++) {
      // odd tries with the job token, even tries without it (public repo: an anonymous read works when the token is throttled)
      const headers = { Accept: 'application/vnd.github+json', ...(i % 2 ? { Authorization: `Bearer ${process.env.GITHUB_TOKEN}` } : {}) };
      const r = await fetch(`https://api.github.com/repos/${process.env.GITHUB_REPOSITORY}/issues/${n}`, { headers }).catch((e) => ({ ok: false, status: String(e.message) }));
      if (r?.ok) issue = await r.json();
      else { console.error(`issue #${n} lookup try ${i}: ${r?.status} ${r?.headers?.get?.('x-ratelimit-remaining') ?? ''}`); await new Promise((res) => setTimeout(res, 2000 * i)); }
    }
  }
  return {
    files, prLabels: pr.labels.map((l) => l.name), body: pr.body || '',
    issueLabels: issue ? issue.labels.map((l) => l.name) : null, issueTitle: issue?.title || '', issueBody: issue?.body || '',
    issueNumber: n || null,
  };
}

// A change to or deletion of an existing test (files: [{status, path}] from `git diff --name-status`): the guard
// only warns about it; merge-pr.mjs holds the merge until the PR has guard:ok.
export const isExistingTestEdit = (f) => f.path.startsWith('game/tests/') && f.status !== 'A' && !matches(f.path, PROTECTED);
export const existingTestEdits = (files) => files.filter(isExistingTestEdit);

// The checks as a function, so `agent-tools precheck` runs the same rules a worker's PR will face.
// files: [{status:'A'|'M'|'D', path}], issueLabels: the task's labels (null = no linked task), prLabels: the PR's labels,
// body: the PR body (draft), issueTitle/issueBody: the task. Returns { fails, notes, lane, type, okLabel }.
export function checkPr({ files, issueLabels, prLabels = [], body = '', issueTitle = '', issueBody = '' }) {
const fails = [], notes = [];
const okLabel = prLabels.includes('guard:ok');

if (issueLabels === null) fails.push('No linked task: the PR body needs "Closes #<issue>".');
const L = issueLabels || [];
const lane = L.find((l) => l.startsWith('lane:'))?.slice(5) || null;
const type = L.find((l) => l.startsWith('type:'))?.slice(5) || null;
const growth = type === 'tool' || L.includes('rule-trial');

// what this task may touch
let scope = [...ALWAYS];
if (lane) {
  const ln = lanes.find((x) => x.id === lane);
  if (!ln) fails.push(`Task lane "${lane}" is not in swarm/lanes.json.`);
  else scope.push(...ln.owns, `swarm/lanes/${lane}.md`);
}
if (type === 'council') {
  const d = /^(D-\d+)/.exec(issueTitle)?.[1];
  if (d) scope.push(`design/decisions/${d}-*/**`, `design/decisions/${d}/**`);
  else fails.push('Council task title must start with its D-number.');
}
if (type === 'research') scope.push('game/spikes/**');
// The task (written by the orchestrator) may list extra paths: "Touches: scripts/enemy-kit.mjs, game/enemies/kit/**".
// Lane tasks use it for a named cross-lane file (e.g. an art task dressing one level scene). Protected files still need guard:ok.
const touches = /^\s*Touches:\s*(.+)$/im.exec(issueBody || '')?.[1];
if (touches) scope.push(...touches.split(',').map((s) => s.trim().replace(/^`|`$/g, '')).filter(Boolean));
else if (growth || (!lane && type !== 'council')) notes.push('No "Touches:" line in the task: only kb/ and CREDITS.md are in scope.');

for (const f of files) {
  const p = f.path;
  if (matches(p, PROTECTED)) {
    if (!okLabel) fails.push(`Protected file ${p}: needs the orchestrator's guard:ok label (GROWTH S3).`);
    continue;
  }
  // Godot writes a .uid next to every script it imports; main lacks some, so any worker's editor run
  // regenerates them. A new .uid is metadata, not a change to another lane's work.
  if (p.endsWith('.uid') && f.status === 'A') continue;
  if (p.startsWith('game/tests/')) {
    // a warning, not a failure (2026-12-12): tasks often order such edits, and a red guard re-ran workers for nothing.
    // scripts/merge-pr.mjs refuses to merge until guard:ok is set (existingTestEdits below).
    if (isExistingTestEdit(f) && !okLabel) notes.push(`Existing test ${p} was ${f.status === 'D' ? 'deleted' : 'changed'}: merge waits for the orchestrator's guard:ok.`);
    continue;
  }
  if (!matches(p, scope)) fails.push(`${p} is outside this task's scope (${lane ? `lane:${lane}` : type || 'no lane'}).`);
}

const proofRaw = section(body, 'Proof');
const hasImg = /!\[[^\]]*\]\([^)\s]+\)|<img[^>]+src=/i.test(proofRaw);
// a proof image shows the game: required when the PR changes it (docs, research notes and tooling show their result in the diff)
// tests and Godot .uid metadata change nothing the player sees: a PR of only those needs no image (2026-12-11:
// four finished Haiku test tasks blocked here). The orchestrator can also waive it for a behaviour with nothing to
// show (e.g. pause on pad disconnect) by writing "Proof: test output" in the task; the PR then pastes the test result.
const touchesGame = files.some((f) => /^(game|art-src)\//.test(f.path) && !f.path.startsWith('game/tests/') && !f.path.endsWith('.uid'));
const proofWaived = /^\s*Proof:\s*test output\b/im.test(issueBody || '');
if (!hasImg && touchesGame && type !== 'council') {
  if (proofWaived && /\b\d+\/\d+ passed\b/.test(proofRaw)) notes.push('Proof image waived by the task ("Proof: test output"); the test result is pasted.');
  else fails.push(`No Proof image in the PR body (this PR changes the game)${proofWaived ? '; the task waives the image: paste the test result line (e.g. "4/4 passed") under Proof instead' : ''}.`);
}
const REF_LANES = ['feel', 'art', 'ui', 'enemies', 'levels'];
if (REF_LANES.includes(lane) && !['council', 'balance', 'research'].includes(type) && !proofWaived && touchesGame) {
  const refs = section(body, 'References');
  if (!refs || /^n\/?a\b/i.test(refs.trim())) fails.push('Empty "References" section: work the player sees or hears needs references from games that do it well (kb/guides/references.md).');
  else if (!/https?:\/\/|kb\/references\//.test(refs)) fails.push('"References" names no link or kb/references/ breakdown.');
  else if (!files.some((f) => f.path.startsWith('kb/references/'))) notes.push('No change to kb/references/: add or update the breakdown so the next task can reuse it.');
}
const learned = section(body, 'Learned');
if (!learned) fails.push('Empty "Learned" section (GROWTH 2): name the gotcha/recipe and its file, or write "nothing new".');
else if (!/nothing new/i.test(learned)) {
  const cited = /[\w./-]+\.(md|gd|json|tscn)/.exec(learned)?.[0];
  if (cited && !files.some((f) => f.path === cited || f.path.endsWith(cited))) notes.push(`Learned cites ${cited}, which this PR doesn't change.`);
}
  return { fails, notes, lane, type, okLabel };
}

const isMain = process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href;
if (isMain) {
  const g = await gather();
  const { files, issueLabels, prLabels, issueTitle, issueNumber } = g;
  const { fails, notes, lane, type, okLabel } = checkPr(g);
  const lines = [
    `## PR guard: ${fails.length ? 'FAIL' : 'PASS'}`,
    `Task: ${issueNumber ? `#${issueNumber} ` : ''}${issueTitle || '(none)'} · scope: ${lane ? `lane:${lane}` : type || 'none'}${okLabel ? ' · guard:ok' : ''} · ${files.length} files`,
    ...fails.map((f) => `- ❌ ${f}`),
    ...notes.map((n) => `- ⚠️ ${n}`),
  ];
  console.log(lines.join('\n'));
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, lines.join('\n') + '\n');
  process.exit(fails.length ? 1 : 0);
}
