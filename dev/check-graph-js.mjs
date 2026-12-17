// The workflow diagram's layout (UX-25), checked where it now happens: ELK, in
// JavaScript. Replaces the WP9 layout specs (spec/services/workflow_graph_layout_spec.rb),
// which pinned a Ruby layout that is gone; see docs/audit/ux-fix-round1-2026-12-17.md
// for which example each check here replaces.
//
//   node dev/check-graph-js.mjs                     the fixtures, through ELK
//   node dev/check-graph-js.mjs --geometry FILE     the same readability checks on
//                                                   a drawing someone else laid out
//   UPDATE_GRAPH_SNAPSHOTS=1 node dev/check-graph-js.mjs   after a deliberate change
//
// The inputs are test/graph/*.json, which spec/services/workflow_graph_drawing_spec.rb
// pins as exactly what the page hands the script: the hub-shaped workflow of the
// 2026-12-16 walk (test/walkthrough/seed.rb, project Delta) and a small chain.
// The engine is the vendored assets/javascripts/elk.bundled.js and the code is
// the shipped assets/javascripts/project_workflow_graph.js, not a copy.
//
// What is asserted is what the walk measured on the old drawing (UX-25):
//   1. one line per arrow the server sent, so a two-way pair is one path, with
//      an arrowhead at each end;
//   2. no line through a box it does not start or end at;
//   3. no two arrowheads on one point;
//   4. the drawing fits the width of the page -- it is scaled down to it, and
//      the page says so when it is -- and keeps its natural size for "full size";
//   5. the same graph gives the same drawing: twice in one run, and the same as
//      the snapshot committed beside the fixture.
// CI runs it beside dev/check-bulk-js.mjs.
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync, existsSync } from 'node:fs';

const require = createRequire(import.meta.url);
const ELK = require('../assets/javascripts/elk.bundled.js');
const graph = require('../assets/javascripts/project_workflow_graph.js');
const here = (path) => new URL(`../${path}`, import.meta.url);

let failures = 0;
function check(what, ok, detail = '') {
  if (!ok) { failures += 1; }
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}${ok || !detail ? '' : ` -- ${detail}`}`);
}

// --- the readability checks, on plain geometry --------------------------------
// boxes: [{id, x, y, w, h}]; lines: [{source, target, both, points: [{x, y}]}]

const INSET = 1; // a line on a box's border touches it; one inside crosses it

function crosses(a, b, box) {
  const x1 = Math.min(a.x, b.x); const x2 = Math.max(a.x, b.x);
  const y1 = Math.min(a.y, b.y); const y2 = Math.max(a.y, b.y);
  const left = box.x + INSET; const right = box.x + box.w - INSET;
  const top = box.y + INSET; const bottom = box.y + box.h - INSET;
  if (x1 === x2) { return x1 > left && x1 < right && y2 > top && y1 < bottom; }
  if (y1 === y2) { return y1 > top && y1 < bottom && x2 > left && x1 < right; }
  // A diagonal (the old drawing's curves, by their control polygon): sample it.
  for (let t = 0; t <= 1; t += 0.02) {
    const x = a.x + (b.x - a.x) * t; const y = a.y + (b.y - a.y) * t;
    if (x > left && x < right && y > top && y < bottom) { return true; }
  }
  return false;
}

function throughBoxes(boxes, lines) {
  const found = [];
  lines.forEach((line) => {
    for (let i = 0; i + 1 < line.points.length; i += 1) {
      boxes.forEach((box) => {
        if (box.id === line.source || box.id === line.target) { return; }
        if (crosses(line.points[i], line.points[i + 1], box)) { found.push(`${line.source}->${line.target} through ${box.id}`); }
      });
    }
  });
  return [...new Set(found)];
}

// An arrowhead is 9 px long and 8 px wide: two closer than that overlap.
const MIN_APART = 9;
function sharedArrowheads(lines) {
  const heads = [];
  lines.forEach((line) => {
    heads.push(line.points[line.points.length - 1]);
    if (line.both) { heads.push(line.points[0]); }
  });
  let shared = 0;
  heads.forEach((head, i) => {
    if (heads.some((other, j) => j !== i && Math.hypot(head.x - other.x, head.y - other.y) < MIN_APART)) { shared += 1; }
  });
  return { heads: heads.length, shared };
}

function readability(name, boxes, lines, expectedLines) {
  check(`${name}: one line per arrow the server sent (${expectedLines})`, lines.length === expectedLines,
        `${lines.length} lines`);
  const through = throughBoxes(boxes, lines);
  check(`${name}: no line passes through a box it does not touch`, through.length === 0, through.join('; '));
  const { heads, shared } = sharedArrowheads(lines);
  check(`${name}: no two of its ${heads} arrowheads on one point`, shared === 0, `${shared} share a point`);
}

// --- a drawing laid out elsewhere (the old WP9 layout, for the red run) -------
const geometryAt = process.argv.indexOf('--geometry');
if (geometryAt > 0) {
  const old = JSON.parse(readFileSync(process.argv[geometryAt + 1], 'utf8'));
  readability(old.name || 'geometry', old.boxes, old.lines, old.expected_lines);
  process.exit(failures ? 1 : 0);
}

// --- the fixtures, through ELK --------------------------------------------------
const update = Boolean(process.env.UPDATE_GRAPH_SNAPSHOTS);

async function drawn(data) {
  const layout = await new ELK().layout(graph.elkGraph(data));
  return { layout, markup: graph.svg(data, layout, '#ffffff') };
}

function geometry(data, layout) {
  const byId = Object.fromEntries(data.edges.map((edge) => [edge.id, edge]));
  return {
    boxes: layout.children.map((n) => ({ id: n.id, x: n.x, y: n.y, w: n.width, h: n.height })),
    lines: layout.edges.map((edge) => ({
      source: byId[edge.id].source, target: byId[edge.id].target, both: byId[edge.id].both,
      points: graph.edgePoints(edge)
    }))
  };
}

// The content width of a Redmine page at 1366 px with no sidebar, and at 1024.
const PAGE_WIDTHS = [1310, 970];

for (const name of ['hub', 'chain', 'kinds']) {
  const data = JSON.parse(readFileSync(here(`test/graph/${name}.json`), 'utf8'));
  const first = await drawn(data);
  const second = await drawn(data);
  const { boxes, lines } = geometry(data, first.layout);

  readability(name, boxes, lines, data.edges.length);

  const paths = first.markup.match(/<path d="[^"]*" class="project-workflow-graph-edge/g) || [];
  check(`${name}: the SVG draws one path per line`, paths.length === data.edges.length, `${paths.length}`);
  const twoWay = data.edges.filter((edge) => edge.both).length;
  const starts = (first.markup.match(/marker-start=/g) || []).length;
  check(`${name}: each two-way line (${twoWay}) carries an arrowhead at its start too`, starts === twoWay, `${starts}`);

  // Boxes above the lines, filled: the node group comes after the edge group.
  check(`${name}: boxes are filled and drawn above the lines`,
        first.markup.indexOf('project-workflow-graph-nodes') > first.markup.indexOf('project-workflow-graph-edges') &&
        !/<rect[^>]*fill="none"/.test(first.markup));

  // Fit to the page: the SVG never draws wider than its container, keeps its
  // natural size in its viewBox for "full size", and the page is told when it
  // was scaled.
  const width = Math.ceil(first.layout.width);
  check(`${name}: scaled to the width of the page`, /style="max-width: 100%; height: auto;"/.test(first.markup) &&
        first.markup.includes(`viewBox="0 0 ${width} `));
  PAGE_WIDTHS.forEach((page) => {
    check(`${name}: at a page of ${page} px it ${width > page ? 'says it is scaled' : 'fits as drawn'} (${width} px)`,
          graph.scaled(width, page) === (width > page));
  });

  // What the WP9 page specs asserted on the server-drawn SVG, now asserted on
  // the drawing the script makes.
  const height = Math.ceil(first.layout.height);
  const inside = lines.every((line) => line.points.every((p) => p.x >= 0 && p.y >= 0 && p.x <= width && p.y <= height)) &&
    boxes.every((b) => b.x >= 0 && b.y >= 0 && b.x + b.w <= width && b.y + b.h <= height);
  check(`${name}: the viewBox contains every box and every point of every line`, inside);
  check(`${name}: an ordinary arrow keeps the theme colour`,
        (first.markup.match(/<path d="[^"]*" class="project-workflow-graph-edge solid[^>]*>/g) || [])
          .every((path) => !path.includes(' stroke="')) && first.markup.includes('stroke="currentColor"'));
  const markersOk = ['', '-conditional', '-fallback'].every((suffix) => first.markup.includes(`<marker id="project-workflow-graph-arrow${suffix}"`)) &&
    first.markup.includes(`fill="${data.styles.conditional.stroke}"`) && first.markup.includes(`fill="${data.styles.fallback.stroke}"`);
  check(`${name}: each colour has an arrowhead of its own`, markersOk);
  check(`${name}: no script, no style and no foreignObject in the drawing`, !/<script|<style|<foreignObject/i.test(first.markup));

  check(`${name}: the same graph gives the same drawing twice`, first.markup === second.markup);
  const snapshot = here(`test/graph/${name}.svg`);
  if (update || !existsSync(snapshot)) { writeFileSync(snapshot, `${first.markup}\n`); }
  check(`${name}: the same drawing as the committed snapshot`, readFileSync(snapshot, 'utf8') === `${first.markup}\n`,
        'run with UPDATE_GRAPH_SNAPSHOTS=1 after a deliberate change, and look at it');
}

// Status names are user input: nothing in one reaches the markup unescaped.
{
  const data = JSON.parse(readFileSync(here('test/graph/chain.json'), 'utf8'));
  data.nodes[1].lines = ['<script>alert(1)</script>', 'a & "b"'];
  data.nodes[1].title = '</title><script>x</script>';
  data.edges[0].title = '"><g onload="x">';
  const { markup } = await drawn(data);
  check('a status name cannot put markup into the drawing',
        !/<script|<g onload/.test(markup) && markup.includes('&lt;script&gt;') && markup.includes('&amp; &quot;b&quot;'));
}

if (failures) {
  console.error(`\n${failures} check(s) failed`);
  process.exit(1);
}
console.log('\nworkflow diagram layout OK');
