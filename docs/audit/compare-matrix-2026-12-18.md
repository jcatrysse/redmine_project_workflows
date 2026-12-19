# Compare as a coloured matrix, and the admin area's links — 2026-12-18

Jan's two answers of 2026-12-18: the comparison is drawn as the edit screen's
matrix with colours ("matrix met kleuren"), and *Administration → Project
workflows* offers the Diagram and Compare links for a selection that names one
workflow (option A, after the stacked variant was measured). Built on
`feature/compare-matrix` from `redmine70-migration` 3c3ac21. Decisions:
`docs/DECISIONS.md`, *Decided (Jan) — 2026-12-18, compare and admin links*.

## Scenarios, written before the walk

Seed: `test/walkthrough/seed.rb` (synthetic). Beta has its own Bug × Developer
transitions (New → In Progress → Resolved/Feedback) and field permissions (Due
date read-only everywhere, Customer ref required in In Progress); Alpha follows
the generic workflow.

| Id | Role | Start | Steps | Expected |
| --- | --- | --- | --- | --- |
| C1 | manager (view + manage) | My page | Projects → Beta → Settings → Project-specific workflows; Developer, Bug, Edit; *Compare with the generic workflow* | the comparison as the edit screen's matrix: green ✓ only in Beta, red struck ✓ only generic, grey ✓ both, empty neither; a legend; the old list folded under *Differences as a list*; author/assignee grids folded when empty; *Open this workflow* leads back |
| C2 | manager | C1 | unfold *Differences as a list* | the list as it was, with the side of every line |
| C3 | manager | C1 | back to the matrix, *Fields permissions* tab, *Compare* | the field grid: Beta's value per cell, the generic value struck through beside it where it differs, green on changed cells |
| C4 | manager | My page | Alpha → Settings → tab; Developer, Bug, Edit | no Compare link while Alpha follows the generic workflow |
| C5 | manager | C4 | *Give own workflow (copy…)*; *Compare* | *identical* message, no matrix |
| C6 | manager | C5 | *Open this workflow*; untick one move, tick another, Save; *Compare* | one red struck cell, one green cell |
| C7 | viewer (view only) | My page | Beta → Settings → tab; Developer, Bug, Edit; *Compare* | the same read-only comparison |
| C8 | reporter, outsider | — | typed address of Beta's comparison | 403 |
| C9 | beheerder (Dutch) | My page | Alpha, take over, Compare | *In beide*, *Verschillen als lijst*, Dutch legend |
| A1 | admin | My page | Administration → Project workflows; Generic, Developer, Bug, Edit | *Workflow diagram* top right, no Compare |
| A2 | admin | A1 | *Workflow diagram* | *Project workflows » Generic » Workflow diagram*: the drawing, diagnostics and table of the generic workflow, *Open this workflow* back to the matrix |
| A3 | admin | A1 | Beta, Developer, Bug, Edit | *Workflow diagram* and *Compare with the generic workflow* top right |
| A4 | admin | A3 | *Compare* | Beta's comparison page |
| A5 | admin | A3 | *Fields permissions* tab | *Compare* leads to the field comparison |
| A6 | admin | A1 | Alpha (follows generic), Edit | *Workflow diagram* only |
| A7 | admin | A1 | Alpha and Beta, Edit; then Generic and Beta; then Bug and Feature | neither link |
| A8 | manager | — | typed address of the generic diagram | 403 |
| K1 | admin | — | Administration → Workflow (core), Developer, Bug, Edit | core's matrix, for the look |

Each in both installations, Chromium and Firefox, 1366 and 1024.

## What changed for a user

| Where | Before (3c3ac21) | After |
| --- | --- | --- |
| *Compare with the generic workflow* | a list of lines, one per difference, the side in the last column | the edit screen's matrix, read-only, coloured per cell (core's `diff_in` green, `diff_out` red and struck, grey for both); a legend above it; the list folded below as *Differences as a list* |
| Its *Fields permissions* tab | the same list | the field grid: the project's value per cell, the generic value struck through beside it where they differ |
| *Administration → Project workflows*, one workflow selected | Copy, Summary, inventory, diagnostics, core's link | the same, plus *Workflow diagram*, and *Compare with the generic workflow* when the one project has its own workflow |
| The generic workflow | no diagram | *Project workflows » Generic » Workflow diagram*, admin only |

## Installations

| | Standalone | Combined |
| --- | --- | --- |
| Redmine | 7.0-stable-GEOxyz `d69b485`, PostgreSQL 16, development | the same commit, own databases |
| This plugin | `aac4fb2` (after), `3c3ac21` (before) | `aac4fb2` (after), `3c3ac21` (before) |
| Other plugins | none | 43 more, every commit in `compare-matrix-2026-12-18/combined-heads.tsv` |
| Data | `test/walkthrough/seed.rb` (synthetic), reseeded before every run | the same |

## Results

Walk `test/walkthrough/09_compare_matrix.mjs`: menus and visible controls only,
typed addresses only to prove a refusal. 24 steps per run.

| Scenario | Result |
| --- | --- |
| C1 | as expected; the matrix keeps core's head (*Current status* / *New statuses allowed*), cells carry a title *Old » New: state* |
| C2 | as expected |
| C3 | as expected; *Due date* shows *Read-only* over a struck *Required* in New |
| C4 | as expected |
| C5 | as expected, after the confirmation the step asks for |
| C6 | as expected |
| C7 | as expected |
| C8 | 403 for both |
| C9 | as expected |
| A1–A6 | as expected |
| A7 | neither link in all three selections |
| A8 | 403 (walked as the viewer, view permission only; the manager is refused by the same `require_admin`) |
| K1 | core's matrix, for the look |

Runs after: standalone and combined, each Chromium and Firefox at 1366 and 1024
(8 runs, 0 horizontal scroll, 0 problems besides the confirmation C5 asks for
and the 403s C8 and A8 ask for). Before: C1 and C3 on 3c3ac21 in both
installations, Chromium and Firefox at 1366.

## Look

Next to core's *Administration → Workflow* matrix (K1) on the same
installation: the same table head, the same row and column headings, the same
checkmark; the field grid has core's *Standard fields* / *Custom fields*
groups. The colours are core's own diff classes, the ones the wiki and journal
diffs use, and every state is also a word in the legend and in each cell's
title, so colour only supports the text. On the combined host the neighbours'
rows (Checklist, Impact, Urgency) appear in the field grid as on core's screen.
At 1024 the heading wraps onto a second line, as it does on the other project
screens.

## Findings

Inside the change, fixed:

- The English description still said *listed below* above a matrix; now
  *shown below*. The other seven locales already said *what follows*.

Outside the change, for the record:

- On *Administration → Project workflows* at 1366 the contextual links wrap
  above the heading. They did so before this change with five links (seen on
  the 2026-12-18 edit-first shots); one or two more links do not change that.
- *Compare* from the administration screen opens the project's comparison
  page, which lives under the project's *Settings*: the admin leaves the
  Administration area. Intended (the comparison is a project screen), noted so
  it is not mistaken for a bug.
- Idea: for a multi-selection the links could become one per project in a
  list. Not built; option A deliberately shows them only for one workflow.
- The combined host's drawio plugin shows its REST API notice on every
  administration page; unrelated.

## Evidence

`compare-matrix-2026-12-18/`: `before/` holds C1 and C3 on 3c3ac21 in both
installations (Chromium 1366 PNG, Firefox 1366 JPG) and their JSON logs;
`after/` holds the entry, key step and result shots in Chromium 1366 (PNG) and
Firefox 1024 (JPG) per installation, and the JSON log of every run.
`combined-heads.tsv` lists the combined host's plugin commits.
