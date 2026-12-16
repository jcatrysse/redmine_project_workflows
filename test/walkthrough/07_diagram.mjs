// Walk 7: the workflow diagram on a hub-shaped workflow (seed.rb, project
// Delta, tracker WT Hub, role Developer): Active with six side statuses in both
// directions, every side status closing, Assigned beside Active, Closed that can
// be reopened. Reached as the project manager by the visible controls, then
// measured: which arrowheads land on the same point, how many paths cross a box
// they do not belong to, how many two-way pairs are drawn as two curves, and how
// much of the drawing is empty. The numbers go to the walk's JSON log.
import fs from 'node:fs';
import { walk } from './lib.mjs';

const t = await walk('diagram');
const p = () => t.page;

await t.login('wt-manager');
await t.menu(/^Projects$/, '#top-menu');
await t.clickLink(/^Delta$/, '#content');
await t.menu(/^Settings$/, '#main-menu');
await t.clickLink(/^Workflow$/, '.tabs');
await t.step('D01-tab', 'Projects > Delta > Settings > Workflow', 'WT Hub x Developer: own workflow, 31 rules');
const row = p().locator('table.project-workflow-settings tbody tr')
  .filter({ has: p().locator('td.name', { hasText: /^WT Hub$/ }) })
  .filter({ has: p().locator('td.name', { hasText: /^Developer$/ }) }).first();
await t.click(row.locator('a', { hasText: 'Workflow diagram' }).first());
const folded = p().locator('details summary').first();
if (await folded.isVisible().catch(() => false)) {
  t.note('D02-folded', 'the drawing was folded behind "show anyway"');
  await t.click(folded);
}
await p().locator('svg').first().waitFor({ timeout: 10000 }).catch(() => {});

// Geometry, read from the SVG the page drew.
const metrics = await p().evaluate(() => {
  const svg = document.querySelector('svg.project-workflow-graph-svg');
  if (!svg) return null;
  const boxes = [...svg.querySelectorAll('.project-workflow-graph-node')].map(g => {
    const r = g.querySelector('rect, ellipse');
    const b = r.getBBox();
    const label = [...g.querySelectorAll('text')].map(x => x.textContent).join(' ').replace(/\s+/g, ' ').trim();
    return { name: label, x: b.x, y: b.y, w: b.width, h: b.height };
  });
  const inside = (pt, b, m = 2) => pt.x > b.x + m && pt.x < b.x + b.w - m && pt.y > b.y + m && pt.y < b.y + b.h - m;
  const near = (pt, b, m = 3) => pt.x >= b.x - m && pt.x <= b.x + b.w + m && pt.y >= b.y - m && pt.y <= b.y + b.h + m;
  const paths = [...svg.querySelectorAll('.project-workflow-graph-edges path')];
  const ends = {};
  let crossings = 0;
  const crossed = [];
  const pairs = new Set();
  paths.forEach(path => {
    const len = path.getTotalLength();
    const start = path.getPointAtLength(0);
    const end = path.getPointAtLength(len);
    const from = boxes.find(b => near(start, b));
    const to = boxes.find(b => near(end, b));
    const key = `${Math.round(end.x)},${Math.round(end.y)}`;
    ends[key] = (ends[key] || 0) + 1;
    if (from && to) pairs.add(`${from.name}>${to.name}`);
    const hit = new Set();
    for (let s = 4; s < len - 4; s += 4) {
      const pt = path.getPointAtLength(s);
      boxes.forEach(b => { if (b !== from && b !== to && inside(pt, b)) hit.add(b.name); });
    }
    crossings += hit.size;
    if (hit.size) crossed.push(`${from?.name}>${to?.name} through ${[...hit].join(', ')}`);
  });
  const twoWay = [...pairs].filter(k => { const [a, b] = k.split('>'); return a < b && pairs.has(`${b}>${a}`); });
  const vb = svg.viewBox.baseVal;
  const boxArea = boxes.reduce((sum, b) => sum + b.w * b.h, 0);
  const sharedEnds = Object.values(ends).filter(n => n > 1);
  return {
    viewBox: `${vb.width}x${vb.height}`, rendered: `${Math.round(svg.getBoundingClientRect().width)}x${Math.round(svg.getBoundingClientRect().height)}`,
    boxes: boxes.length, paths: paths.length,
    arrowheadsSharingAPoint: sharedEnds.reduce((a, b) => a + b, 0), largestPileOfArrowheads: Math.max(0, ...sharedEnds),
    pathBoxCrossings: crossings, crossed,
    twoWayPairsDrawnAsTwoCurves: twoWay.length,
    boxAreaPercentOfDrawing: Math.round((100 * boxArea) / (vb.width * vb.height)),
    columns: [...new Set(boxes.map(b => Math.round(b.x)))].length,
    layout: boxes.map(b => `${b.name}@${Math.round(b.x)},${Math.round(b.y)}`),
  };
});
t.note('D02-metrics', JSON.stringify(metrics));
await t.step('D02-diagram', 'Click "Workflow diagram" on the WT Hub x Developer row', 'A drawing in which each move can be followed', { extra: { metrics } });
const figure = p().locator('div.project-workflow-graph').first();
if (await figure.count()) {
  await figure.screenshot({ path: `${process.env.WT_OUT || 'docs/audit/ux-2026-12-16'}/${t.INSTALL}-diagram-D03-figure-${t.BROWSER}-${t.WIDTH}.png` });
  t.note('D03-figure', 'the drawing alone, as it renders');
}
// The SVG itself, whole: the screenshot shows only what the scroll box shows.
const svgMarkup = await p().locator('svg.project-workflow-graph-svg').evaluate(e => e.outerHTML).catch(() => null);
if (svgMarkup && t.BROWSER === 'chromium' && t.WIDTH === 1366) {
  fs.writeFileSync(`${process.env.WT_OUT || 'docs/audit/ux-2026-12-16'}/${t.INSTALL}-diagram-D04-drawing.svg`, svgMarkup);
}
await t.done();
