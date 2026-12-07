#!/usr/bin/env node
// One-time setup of the GitHub side of the swarm. Safe to re-run: everything is create-or-update.
//
//   node scripts/bootstrap.mjs [owner/repo] [--dry-run]
//
// Needs: the GitHub CLI (`gh`) logged in as a repo admin, and at least one commit on `main`
// (branch protection and the proofs release both need a branch to point at).
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const args = process.argv.slice(2);
const DRY = args.includes('--dry-run') || args.includes('--dry');
const read = (p) => JSON.parse(readFileSync(join(root, p), 'utf8'));
const agents = read('swarm/agents.json');
const lanes = read('swarm/lanes.json').lanes;

function gh(argv, { input, allowFail = false } = {}) {
  if (DRY) { console.log(`  [dry-run] gh ${argv.join(' ')}`); return { ok: true, out: '' }; }
  const r = spawnSync('gh', argv, { input, encoding: 'utf8' });
  const ok = r.status === 0;
  if (!ok && !allowFail) {
    console.error(`  ✗ gh ${argv.join(' ')}\n    ${(r.stderr || r.stdout || '').trim()}`);
    process.exitCode = 1;
  }
  return { ok, out: (r.stdout || '').trim(), err: (r.stderr || '').trim() };
}

const repo = args.find((a) => a.includes('/')) || gh(['repo', 'view', '--json', 'nameWithOwner', '-q', '.nameWithOwner']).out;
if (!repo && !DRY) { console.error('Could not tell which repo. Pass owner/repo.'); process.exit(1); }
const R = repo || 'owner/repo';
console.log(`Setting up ${R}${DRY ? ' (dry run)' : ''}\n`);

// ---------- 1. labels ----------
console.log('Labels');
const hex = (c) => c.replace('#', '');
const LABELS = [
  ['status:ready', 'c3cbc4', 'Open for a worker to claim'],
  ['status:claimed', 'f0b323', 'A worker is on it'],
  ['status:review', '2a7884', 'PR open, waiting for orchestrator review'],
  ['status:blocked', 'c9261e', 'Stuck; the status comment says why'],
  ['needs:nefer', 'c9261e', 'A design call or playtest only Nefer can give'],
  ['priority:high', 'c9261e', 'Claimed before anything else'],
  ['resume', 'f0b323', 'Released from an offline worker; continue on its branch'],
  ['source:sweep', '8c74c9', 'Filed from a visual sweep'],
  ['asset:hero', 'ee7fac', 'Seen up close: hand-quality retopo, bigger budget'],
  ['playtest', '2c7a57', 'Human playtest report for the orchestrator to triage'],
  ['outcome:infeasible', '8c74c9', 'Proven impossible as written; counts as finished (GROWTH S1)'],
  ['rule-trial', '2a7884', 'A measured change to how agents work (GROWTH 6)'],
  ['source:retro', '8c74c9', 'Filed from a retro (GROWTH 3)'],
  ['tier:execution', '2c7a57', 'Fully specified: any worker may claim. No tier label = judgment (Sonnet/Neon only)'],
  ['to:orchestrator', 'c9261e', 'A message or direction for the orchestrator from Nefer'],
  ['guard:ok', 'c9261e', 'Orchestrator only: PR may touch protected files'],
  ['tool:imagegen', 'ee7fac', 'Needs image generation (Nano Banana in Antigravity): kb/guides/image-generation.md'],
  ['tool:rigging', 'ee7fac', 'Needs UniRig + SkinTokens: only machines listing "rigging" may claim'],
  ['swarm:heartbeat', '161b19', 'Pinned: worker heartbeats'],
  ['swarm:contracts', '161b19', 'Pinned: cross-lane contracts'],
  ['swarm:decisions', '161b19', 'Pinned: decisions log'],
  ['swarm:paused', 'f0b323', 'On the heartbeat issue: all workers stop claiming'],
  ...['feature', 'fix', 'art', 'audio', 'tech', 'research', 'council', 'tool', 'balance'].map((t) => [`type:${t}`, 'dfe4de', `Task type: ${t}`]),
  ...lanes.map((l) => [`lane:${l.id}`, hex(l.color), `${l.name}: ${l.about}`.slice(0, 100)]),
  ...agents.workers.map((w) => [`agent:${w.id}`, ({ claude: '161b19', gemini: '2a7884' })[w.kind] || '6a4ce2', `Held by ${w.id} (${w.person})`]),
];
for (const [name, color, desc] of LABELS) {
  const r = gh(['label', 'create', name, '--repo', R, '--color', color, '--description', desc, '--force']);
  if (r.ok) console.log(`  ✓ ${name}`);
}

// ---------- 2. pinned shared threads ----------
console.log('\nShared threads');
const THREADS = [
  ['swarm:heartbeat', 'Swarm heartbeat',
    'Each worker (and the orchestrator) owns ONE comment here and edits it every 5 minutes. Format in `swarm/PROTOCOL.md` → Heartbeat.\n\nAdd the label `swarm:paused` to this issue to stop all claiming.'],
  ['swarm:contracts', 'Contracts',
    'How lanes talk to each other. Only the orchestrator writes here: one comment per contract, edited in place. Format in `swarm/PROTOCOL.md` → Contracts.\n\n## Index\n_(none yet)_'],
  ['swarm:decisions', 'Decisions',
    'Every question the orchestrator settled. Only the orchestrator writes here: one comment per decision. Format in `swarm/PROTOCOL.md` → Decisions.\n\n`final` = settled · `pending-ok` = waiting for Nefer, work continues on the best guess · `overruled` = Nefer changed it.'],
];
for (const [label, title, body] of THREADS) {
  const existing = gh(['issue', 'list', '--repo', R, '--label', label, '--state', 'open', '--json', 'number', '-q', '.[0].number'], { allowFail: true }).out;
  let num = existing;
  if (existing) console.log(`  ✓ ${title} already exists (#${existing})`);
  else {
    const r = gh(['issue', 'create', '--repo', R, '--title', title, '--label', label, '--body', body]);
    num = r.out.split('/').pop();
    if (r.ok) console.log(`  ✓ created ${title} (#${num})`);
  }
  if (num) gh(['issue', 'pin', num, '--repo', R], { allowFail: true });
}

// ---------- 3. proofs release ----------
console.log('\nProofs release');
if (gh(['release', 'view', 'proofs', '--repo', R], { allowFail: true }).ok && !DRY) console.log('  ✓ already exists');
else {
  const r = gh(['release', 'create', 'proofs', '--repo', R, '--prerelease', '--title', 'Proofs',
    '--notes', 'Proof images and visual sweep captures, uploaded by workers and the orchestrator. Never delete this release.']);
  if (r.ok) console.log('  ✓ created');
}

// ---------- 4. branch protection on main ----------
console.log('\nBranch protection (main)');
const protection = {
  required_status_checks: { strict: true, contexts: ['build', 'guard'] }, // game-build.yml job; strict = PR must be up to date with main
  enforce_admins: true, // nobody pushes to main directly, the owner's account included
  required_pull_request_reviews: null, // the orchestrator merges after its own review; no human approval step
  // accounts are shared by several agents, so merges are controlled by the agents' tools + the merge audit (GROWTH S3), not by account
  restrictions: null,
  allow_force_pushes: false,
  allow_deletions: false,
  required_linear_history: true,
};
const bp = gh(['api', '-X', 'PUT', `repos/${R}/branches/main/protection`, '--input', '-'], { input: JSON.stringify(protection) });
if (bp.ok) console.log('  ✓ PRs only (no direct pushes, admins included), build + guard checks required, branch must be up to date. Merges are checked by the merge-audit workflow.');

// ---------- 5. GitHub Pages from Actions ----------
console.log('\nGitHub Pages');
const pg = gh(['api', '-X', 'POST', `repos/${R}/pages`, '-f', 'build_type=workflow'], { allowFail: true });
if (pg.ok) console.log('  ✓ enabled (deploys from the dashboard workflow)');
else if (/already|409/i.test(pg.err)) {
  const up = gh(['api', '-X', 'PUT', `repos/${R}/pages`, '-f', 'build_type=workflow']);
  if (up.ok) console.log('  ✓ already enabled, switched to workflow builds');
} else { console.error(`  ✗ ${pg.err}`); process.exitCode = 1; }

// ---------- 6. merge settings ----------
console.log('\nMerge settings');
const ms = gh(['api', '-X', 'PATCH', `repos/${R}`, '-F', 'allow_squash_merge=true', '-F', 'allow_merge_commit=false',
  '-F', 'allow_rebase_merge=false', '-F', 'delete_branch_on_merge=true', '-F', 'allow_update_branch=true']);
if (ms.ok) console.log('  ✓ squash merges only, branches deleted after merge, "update branch" button on');

console.log(`
Done. Still by hand:
  1. Add your two teammates as collaborators (Settings → Collaborators), with Write access.
  2. Each worker's laptop: git, gh (logged in), Git LFS, Godot ${read('swarm/tools.json').tools.godot.version}, and the tools in swarm/tools.json.
  3. Run "dashboard" once from the Actions tab to publish the first page.
`);
