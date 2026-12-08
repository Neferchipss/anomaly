#!/usr/bin/env node
// Counts a council vote. Rules: swarm/COUNCIL.md → Counting.
// Usage: node scripts/council-tally.mjs design/decisions/D-001-enemy-roster [--dry]
import { readFileSync, readdirSync, writeFileSync, existsSync } from 'node:fs';
import { join, basename } from 'node:path';
import { councilSeats, sitsOnCouncil, currentModel, modelFromLabel, modelInfo, roster } from './roster.mjs';

const dir = process.argv[2];
const dry = process.argv.includes('--dry');
if (!dir || !existsSync(dir)) { console.error('usage: council-tally.mjs <decision folder> [--dry]'); process.exit(2); }

const DEFAULT_WEIGHTS = { pillars: 3, fit: 2, fun: 2, buildable: 2, clarity: 1 };
const TIE_POINTS = 3, PASS_SCORE = 60;

const lastJson = (text, file) => {
  const blocks = [...text.matchAll(/```json\s*\n([\s\S]*?)```/g)];
  if (!blocks.length) return null;
  try { return JSON.parse(blocks.at(-1)[1]); } catch (e) { throw new Error(`${file}: bad json block: ${e.message}`); }
};

// weights: optional json block in brief.md with { "weights": {...} }
let weights = DEFAULT_WEIGHTS;
const briefPath = join(dir, 'brief.md');
if (existsSync(briefPath)) {
  const b = lastJson(readFileSync(briefPath, 'utf8'), 'brief.md');
  if (b?.weights) weights = b.weights;
}
const wSum = Object.values(weights).reduce((a, b) => a + b, 0);

const propDir = join(dir, 'proposals');
const proposals = existsSync(propDir)
  ? readdirSync(propDir).filter((f) => /^[A-Z]\.md$/.test(f)).map((f) => f[0]).sort()
  : [];
if (proposals.length < 2) { console.error('need at least 2 proposals in proposals/'); process.exit(1); }

const ballotDir = join(dir, 'ballots');
const files = existsSync(ballotDir) ? readdirSync(ballotDir).filter((f) => f.endsWith('.md')) : [];
const agents = JSON.parse(readFileSync(new URL('../swarm/agents.json', import.meta.url), 'utf8'));
const kindOf = Object.fromEntries(agents.workers.map((w) => [w.id, w]));

const ballots = [], problems = [];
for (const f of files) {
  const j = lastJson(readFileSync(join(ballotDir, f), 'utf8'), f);
  if (!j) { problems.push(`${f}: no json block, ignored`); continue; }
  j.voter ||= basename(f, '.md');
  ballots.push(j);
}

// per-ballot weighted score (0-100) for each proposal
const score100 = (s) => {
  let t = 0;
  for (const [k, w] of Object.entries(weights)) {
    const v = Number(s?.[k]);
    if (!(v >= 1 && v <= 5)) throw new Error(`score "${k}" must be 1-5, got ${s?.[k]}`);
    t += w * (v - 1) / 4;
  }
  return (t / wSum) * 100;
};

const per = Object.fromEntries(proposals.map((p) => [p, []])); // p -> [{voter, score, fit}]
for (const b of ballots) {
  for (const p of proposals) {
    if (p === b.authored) continue; // never your own
    if (!b.scores?.[p]) { problems.push(`${b.voter}: no score for ${p}`); continue; }
    try { per[p].push({ voter: b.voter, score: score100(b.scores[p]), fit: Number(b.scores[p].fit) }); }
    catch (e) { problems.push(`${b.voter} → ${p}: ${e.message}`); }
  }
}

const mean = (a) => (a.length ? a.reduce((x, y) => x + y, 0) / a.length : 0);
// standard gate (COUNCIL.md → The ballot): a proposal a majority marks "standard": false is out
const failsStandard = (p) => ballots.filter((b) => b.standard && b.standard[p] === false).length > ballots.length / 2;
const gated = proposals.filter(failsStandard);
const table = proposals.filter((p) => !failsStandard(p)).map((p) => ({
  p, score: mean(per[p].map((x) => x.score)), fit: mean(per[p].map((x) => x.fit)), votes: per[p].length,
})).sort((a, b) => b.score - a.score);

// tie-break: head-to-head among voters who scored both, then fit
let [first, second] = table, tieNote = '';
if (second && first.score - second.score < TIE_POINTS) {
  let a = 0, b = 0;
  for (const v of ballots) {
    const sa = per[first.p].find((x) => x.voter === v.voter), sb = per[second.p].find((x) => x.voter === v.voter);
    if (sa && sb) { if (sa.score > sb.score) a++; else if (sb.score > sa.score) b++; }
  }
  if (b > a || (a === b && second.fit > first.fit)) [first, second] = [second, first];
  tieNote = `Top two within ${TIE_POINTS} points: decided head-to-head (${Math.max(a, b)}–${Math.min(a, b)})${a === b ? ', then by fit' : ''}.`;
}

// quorum
const voters = ballots.map((b) => kindOf[b.voter]).filter(Boolean);
const kinds = new Set(voters.map((w) => w.kind)), machines = new Set(voters.map((w) => w.machine));
const kindCount = (k) => voters.filter((w) => w.kind === k).length;
// seats come from swarm/agents.json → council (2026-12-07: Claude only, 3 voters)
// models change: a ballot's "model" field (what the voter ran) beats agents.json; seats = council-capable workers now
// voters write either the model name ("sonnet") or its label ("Gemini Neon (low)"): both mean the same model
const modelOfBallot = (b) => modelFromLabel(b.model) || b.model || currentModel(b.voter);
const seats = councilSeats(Object.fromEntries(ballots.filter((b) => b.model).map((b) => [b.voter, modelOfBallot(b)])));
const seated = ballots.filter((b) => sitsOnCouncil(modelOfBallot(b))).length;
for (const b of ballots) if (!sitsOnCouncil(modelOfBallot(b))) problems.push(`${b.voter}: its model (${modelOfBallot(b)}) doesn't sit on councils; ballot counted anyway`);
// a council opens agents.json → council.ballots ballots, filled by voter workers (NEFER 2026-12-07); quorum counts against that,
// and a full quorum needs both model families (independent judgment now that all voters may run on one machine)
const families = new Set(ballots.map((b) => modelInfo(modelOfBallot(b)).family).filter(Boolean));
const council = { voters: roster.council?.ballots || seats.length };
const quorum = seated >= council.voters && families.size >= 2 ? 'full' : seated >= Math.max(3, council.voters - 1) ? 'degraded' : 'none';

// amendments
const allAm = ballots.flatMap((b) => (b.amendments || []).map((a) => ({ ...a, by: b.voter })));
// ballots are blind, so voters reuse ids ("C-1"): a voter with its own amendment of that id means its own, not another's
const support = (am) => ballots.filter((b) => (b.support || []).includes(am.id)
  && (b.voter === am.by || !allAm.some((x) => x.id === am.id && x.by === b.voter))).length;
const majority = Math.floor(ballots.length / 2) + 1;
const passed = first.score >= PASS_SCORE && quorum !== 'none';
// Blind voters often write the same change separately ("use ambience_2", "use ambience_2 (jitter 2.3 ms) instead of
// ambience_1"): D-007 counted a 5-of-5 request as five 1/5 amendments. Same target + same core text = one amendment,
// supported by every voter who supports any of its ids (same own-id rule as above).
const coreOf = (c) => String(c || '').toLowerCase().replace(/\([^)]*\)/g, ' ').split(/\binstead of\b|[;:—]| - /)[0]
  .replace(/[^a-z0-9_.]+/g, ' ').trim();
const groups = new Map();
for (const a of allAm) {
  const k = `${a.to}\u0000${coreOf(a.change) || a.id}`;
  if (!groups.has(k)) groups.set(k, []);
  groups.get(k).push(a);
}
const supporters = (am) => ballots.filter((b) => (b.support || []).includes(am.id)
  && (b.voter === am.by || !allAm.some((x) => x.id === am.id && x.by === b.voter))).map((b) => b.voter);
const ams = [...groups.values()].map((g) => {
  const n = new Set(g.flatMap(supporters)).size;
  const a = g.reduce((best, x) => (String(x.change).length > String(best.change).length ? x : best), g[0]);
  return { ...a, id: g.map((x) => x.id).join(' + '), by: [...new Set(g.map((x) => x.by))].join(', '), n, ok: a.to === first.p && n >= majority };
});

const f1 = (n) => n.toFixed(1);
const out = [
  `# Result: ${basename(dir)}`,
  '',
  `Counted ${new Date().toISOString()} by \`scripts/council-tally.mjs\`. Ballots: ${ballots.length} · Quorum: **${quorum}** (${seated} of ${council.voters} council seats voted: ${[...new Set(ballots.map(modelOfBallot))].map((m) => `${m} ${ballots.filter((b) => modelOfBallot(b) === m).length}`).join(', ')}; machines ${machines.size}).`,
  '',
  passed
    ? `## Winner: proposal ${first.p} (${f1(first.score)} / 100)`
    : quorum === 'none'
      ? '## No result: fewer than 3 valid ballots'
      : `## No winner: best was ${first.p} at ${f1(first.score)}, below the ${PASS_SCORE} needed. Round 2: rewrite the brief from the critiques.`,
  tieNote,
  '',
  '| Proposal | Score | Mean fit | Ballots counted |',
  '|---|---|---|---|',
  ...[first, second, ...table.filter((t) => t !== first && t !== second)].filter(Boolean)
    .map((t) => `| ${t.p} | ${f1(t.score)} | ${f1(t.fit)} | ${t.votes} |`),
  '',
  `Weights: ${Object.entries(weights).map(([k, v]) => `${k} ×${v}`).join(', ')}. Self-scores dropped.`,
  ...(gated.length ? [`Out by the standard gate (a majority marked it failing NEFER's standard): ${gated.join(', ')}.`] : []),
  '',
  '## Amendments',
  ams.length ? `Pass with ${majority} of ${ballots.length} supporting, and only on the winner.` : '_None proposed._',
  ...ams.map((a) => `- ${a.ok && passed ? '**PASSED**' : 'dropped'} \`${a.id}\` → ${a.to} (${a.n}/${ballots.length}, by ${a.by}): ${a.change}`),
  '',
  ...(problems.length ? ['## Problems', ...problems.map((p) => `- ${p}`), ''] : []),
].join('\n');

// machine-readable copy for the dashboard (scripts/build-status.mjs)
const json = {
  counted_at: new Date().toISOString(),
  outcome: passed ? 'winner' : quorum === 'none' ? 'no-quorum' : 'no-winner',
  winner: passed ? first.p : null, pass_score: PASS_SCORE, quorum, tie_note: tieNote || null,
  weights, voters: ballots.map((b) => ({ id: b.voter, authored: b.authored ?? null })),
  scores: [first, second, ...table.filter((t) => t !== first && t !== second)].filter(Boolean)
    .map((t) => ({ p: t.p, score: Math.round(t.score * 10) / 10, fit: Math.round(t.fit * 10) / 10, ballots: t.votes })),
  matrix: Object.fromEntries(proposals.map((p) => [p, Object.fromEntries(per[p].map((x) => [x.voter, Math.round(x.score)]))])),
  standard_failed: gated,
  amendments: ams.map((a) => ({ id: a.id, to: a.to, change: a.change, by: a.by, support: a.n, passed: a.ok && passed })),
  problems,
};
if (dry) console.log(out);
else {
  writeFileSync(join(dir, 'result.md'), out + '\n');
  writeFileSync(join(dir, 'result.json'), JSON.stringify(json, null, 2) + '\n');
  console.log(out);
}
process.exit(passed ? 0 : 3);
