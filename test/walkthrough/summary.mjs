// Reads every walk log in WT_OUT (default docs/audit/ux-2026-12-16) and prints,
// per walk and step, what differs between installations, browsers and widths:
// the page heading, the current menu items, the flash, a horizontal page
// scroll, browser problems and failed checks. Run after the walks:
//   node test/walkthrough/summary.mjs
import fs from 'node:fs';
import path from 'node:path';

const OUT = process.env.WT_OUT || 'docs/audit/ux-2026-12-16';
const logs = fs.readdirSync(OUT).filter(f => f.endsWith('.json') && !f.startsWith('effect-checks'))
  .map(f => JSON.parse(fs.readFileSync(path.join(OUT, f), 'utf8')));
const checks = fs.readdirSync(OUT).filter(f => f.startsWith('effect-checks'))
  .map(f => ({ f, c: JSON.parse(fs.readFileSync(path.join(OUT, f), 'utf8')) }));

const configs = logs.map(l => `${l.walk}/${l.install}/${l.browser}/${l.width}`).sort();
console.log(`Runs (${configs.length}):\n  ${configs.join('\n  ')}\n`);

for (const l of logs.sort((a, b) => `${a.walk}${a.install}${a.browser}${a.width}`.localeCompare(`${b.walk}${b.install}${b.browser}${b.width}`))) {
  const odd = l.steps.filter(s => s.id && !s.note && (s.problems?.some(p => !p.startsWith('dialog(')) || s.hScroll));
  const last = l.steps[l.steps.length - 1];
  console.log(`${l.walk} ${l.install} ${l.browser} ${l.width}: ${l.steps.length} entries, last ${last?.id}`);
  for (const s of odd) {
    console.log(`   ${s.id}${s.hScroll ? ' HSCROLL' : ''} ${(s.problems || []).filter(p => !p.startsWith('dialog(')).join(' | ')}`);
  }
}
console.log('\nEffect checks:');
for (const { f, c } of checks) {
  const failed = c.filter(x => !x.ok);
  console.log(`  ${f}: ${c.filter(x => x.ok).length}/${c.length} ok${failed.length ? ' FAILED: ' + failed.map(x => x.id).join(', ') : ''}`);
}
