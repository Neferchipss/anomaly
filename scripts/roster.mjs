// Shared model/seat logic for worker.mjs, council-tally.mjs and build-status.mjs.
// Models change: everything here is derived from swarm/agents.json → models + each worker's current model.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
export const roster = JSON.parse(readFileSync(join(root, 'swarm/agents.json'), 'utf8'));

const FALLBACK = { label: null, tiers: ['execution'], council: false }; // unknown model: safest abilities
export const modelInfo = (model) => ({ ...FALLBACK, label: model, ...(roster.models?.[model] || {}) });

// live: { [workerId]: modelName } from heartbeats; overrides agents.json when present
export function currentModel(workerId, live = {}) {
  return live[workerId] || roster.workers.find((w) => w.id === workerId)?.model || null;
}
export const tiersOf = (model) => modelInfo(model).tiers;
export const sitsOnCouncil = (model) => Boolean(modelInfo(model).council);
export const modelLabel = (model) => modelInfo(model).label || model;

// heartbeat line "model: Gemini Neon" → model name
export function modelFromLabel(label) {
  if (!label) return null;
  const l = label.trim().toLowerCase();
  return Object.entries(roster.models || {}).find(([name, m]) => name === l || (m.label || '').toLowerCase() === l)?.[0] || null;
}

export function councilSeats(live = {}) {
  return roster.workers.filter((w) => sitsOnCouncil(currentModel(w.id, live))).map((w) => w.id);
}

// API model id (e.g. "claude-sonnet-5-5") → model name in agents.json, by its "match" substrings
export function modelFromId(id) {
  if (!id) return null;
  const l = String(id).toLowerCase();
  return Object.entries(roster.models || {}).find(([, m]) => (m.match || []).some((s) => l.includes(String(s).toLowerCase())))?.[0] || null;
}
