// A new `.uid` sidecar is stray when its script/shader already exists on origin/main: main owns every
// existing script's uid, so a different or extra one is only Godot noise (task #976).
// `files` = [{status, path}] from `git diff --name-status origin/main...HEAD`; `onMain(path)` says whether origin/main has it.
export function strayUids(files, onMain) {
  return files.filter((f) => f.status === 'A' && /\.uid$/i.test(f.path) && !onMain(f.path) && onMain(f.path.replace(/\.uid$/i, '')));
}

// `node scripts/uid-stray.mjs --self-check`
if (process.argv[1]?.endsWith('uid-stray.mjs') && process.argv.includes('--self-check')) {
  const main = new Set(['game/a.gd', 'game/a.gd.uid', 'game/b.gd']);
  const got = strayUids([
    { status: 'A', path: 'game/b.gd.uid' },   // script on main, uid new -> stray
    { status: 'A', path: 'game/new.gd.uid' }, // script added by the PR -> kept
    { status: 'M', path: 'game/a.gd.uid' },   // already on main -> not ours to drop
  ], (p) => main.has(p)).map((f) => f.path);
  if (got.length !== 1 || got[0] !== 'game/b.gd.uid') { console.error(`uid-stray self-check FAILED: ${got}`); process.exit(1); }
  console.log('uid-stray self-check ok');
}
