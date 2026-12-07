#!/usr/bin/env node
// Merge audit (swarm/GROWTH.md S3): runs on every push to main. GitHub accounts are shared by several agents
// (any machine's account may run the orchestrator AND workers), so GitHub can't tell who merged. Instead every
// merge must follow an orchestrator review marker on the PR for the exact head commit that was merged:
//   <!-- swarm:review verdict=pass sha=<head sha> -->
// No marker → pause the swarm and raise a priority issue for Nefer and the orchestrator.
// Local check of one PR:  node scripts/merge-audit.mjs --pr 12
import { readFileSync } from 'node:fs';

const REPO = process.env.GITHUB_REPOSITORY;
const api = async (path, opts = {}) => {
  const r = await fetch(`https://api.github.com/repos/${REPO}${path}`, {
    ...opts, headers: { Authorization: `Bearer ${process.env.GITHUB_TOKEN}`, Accept: 'application/vnd.github+json', ...(opts.headers || {}) },
  });
  if (!r.ok && r.status !== 404) throw new Error(`${r.status} ${path}`);
  return r.status === 404 ? null : r.json();
};
const arg = (k) => { const i = process.argv.indexOf(`--${k}`); return i > 0 ? process.argv[i + 1] : null; };

async function prsForPush() {
  if (arg('pr')) return [await api(`/pulls/${arg('pr')}`)];
  const ev = JSON.parse(readFileSync(process.env.GITHUB_EVENT_PATH, 'utf8'));
  const out = [];
  for (const c of ev.commits || []) {
    const pulls = await api(`/commits/${c.id}/pulls`, { headers: { Accept: 'application/vnd.github+json' } }) || [];
    for (const p of pulls) if (p.merged_at && !out.some((x) => x.number === p.number)) out.push(p);
    if (!pulls.length) out.push({ number: null, title: c.message.split('\n')[0], head: { sha: c.id }, direct: true });
  }
  return out;
}

async function audit(pr) {
  if (pr.direct) return `commit ${pr.head.sha.slice(0, 7)} ("${pr.title}") reached main without a PR`;
  const comments = await api(`/issues/${pr.number}/comments?per_page=100`) || [];
  const reviews = await api(`/pulls/${pr.number}/reviews?per_page=100`) || [];
  const bodies = [...comments.map((c) => c.body || ''), ...reviews.map((r) => r.body || '')];
  const ok = bodies.some((b) => new RegExp(`<!-- swarm:review verdict=pass sha=${pr.head.sha}\\b`).test(b));
  return ok ? null : `PR #${pr.number} "${pr.title}" was merged without an orchestrator review marker for its head commit ${pr.head.sha.slice(0, 7)}`;
}

const problems = [];
for (const pr of await prsForPush()) { const p = await audit(pr); if (p) problems.push(p); }
if (!problems.length) { console.log('merge audit: every merge was reviewed'); process.exit(0); }
console.log(problems.join('\n'));
if (arg('pr')) process.exit(1);

// pause the swarm and raise it
const hb = (await api('/issues?labels=swarm:heartbeat&state=open&per_page=1'))?.[0];
if (hb) await api(`/issues/${hb.number}/labels`, { method: 'POST', body: JSON.stringify({ labels: ['swarm:paused'] }) });
await api('/issues', {
  method: 'POST',
  body: JSON.stringify({
    title: 'Unreviewed merge into main: swarm paused',
    labels: ['priority:high', 'needs:nefer', 'to:orchestrator'],
    body: `The merge audit found:\n${problems.map((p) => `- ${p}`).join('\n')}\n\nOnly the orchestrator merges, after posting \`<!-- swarm:review verdict=pass sha=<head sha> -->\` (swarm/ORCHESTRATOR.md → Reviewing). The swarm is paused (\`swarm:paused\` on the heartbeat issue).\n\n**Orchestrator:** check the merged change like a review. If it doesn't pass, revert it per PROTOCOL → Broken main. Find which agent merged it from the run logs and the PR's signatures.\n**Nefer:** remove \`swarm:paused\` once it's handled.\n\n— merge audit (GitHub Actions)`,
  }),
});
process.exit(1);
