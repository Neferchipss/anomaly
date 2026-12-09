// node --test scripts/pr-guard.test.mjs : the guard's checks as used by `agent-tools precheck`
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { checkPr } from './pr-guard.mjs';

const GOOD = '### Proof\n![x](https://a/b.png)\n### References\nhttps://example.com and kb/references/x.md\n### Learned\nnothing new\n';
const task = { issueLabels: ['lane:ui', 'type:feature'], issueTitle: 't', issueBody: '' };
const A = (path) => ({ status: 'A', path });
const M = (path) => ({ status: 'M', path });
const has = (r, re) => r.fails.some((f) => re.test(f));

test('clean PR passes', () => {
  assert.deepEqual(checkPr({ ...task, files: [A('game/ui/a.gd')], body: GOOD }).fails, []);
});
test('out-of-lane .import file is reported', () => {
  assert.ok(has(checkPr({ ...task, files: [A('game/ui/a.gd'), M('game/enemies/x.png.import')], body: GOOD }), /game\/enemies\/x\.png\.import is outside/));
});
test('empty References on a visual-lane task fails', () => {
  assert.ok(has(checkPr({ ...task, files: [A('game/ui/a.gd')], body: GOOD.replace(/References\n.*\n/, 'References\n\n') }), /References/));
});
test('modified existing test fails, new test passes', () => {
  assert.ok(has(checkPr({ ...task, files: [M('game/tests/test_a.gd')], body: GOOD }), /Existing test/));
  assert.deepEqual(checkPr({ ...task, files: [A('game/tests/test_new.gd')], body: GOOD }).fails, []);
});
test('missing Learned line fails', () => {
  assert.ok(has(checkPr({ ...task, files: [A('game/ui/a.gd')], body: GOOD.replace(/### Learned[\s\S]*/, '### Learned\n') }), /Learned/));
});
test('no linked task fails', () => {
  assert.ok(has(checkPr({ files: [], issueLabels: null, body: GOOD }), /No linked task/));
});
