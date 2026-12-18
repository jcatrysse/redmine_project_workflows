# The edit screen first — 2026-12-18

Jan's decision of 2026-12-18: both workflow areas open on the edit screen, as
Redmine's own *Administration → Workflow* does. Built on `fix/edit-screen-first`
from `redmine70-migration` 25970ff. Decisions: `docs/DECISIONS.md`, *Decided
(Jan) — 2026-12-18* and the two sections after it.

## What changed for a user

| Where | Before (25970ff) | After |
| --- | --- | --- |
| *Administration → Project workflows* | *Project workflows » Summary*: a count table, a project selector, Apply | *Project workflows*: Project, Role, Tracker, Edit and *Only display statuses…*, no matrix until Edit. Copy, Summary, Workflow inventory, diagnostics and *Redmine's own workflow* top right |
| The summary | the landing | *Summary* top right, content unchanged; a count opens the edit screen with that tracker, role and project filled in |
| A project's *Project-specific workflows* tab | the per-tracker list | Role and Tracker of the project, Edit, the status filter; *Summary* top right |
| The project's per-tracker list | the tab | *Settings » Project-specific workflows » Summary*, content unchanged, its links into the edit screen |
| The project matrix head | *Tracker: X Role: Y*, a status-filter form, *Settings* top right | the selection form (Role, Tracker, Edit, filter) above the state box, as core keeps its selects above the matrix; *Summary* top right |
| Core's cross-link, the area's crumbs | to the summary | to the edit screen |

The selection is in the address throughout: reload, back and bookmarks keep it,
and the *Fields permissions* tab carries it.

## Installations

| | Standalone | Combined |
| --- | --- | --- |
| Redmine | 7.0-stable-GEOxyz `d69b485`, PostgreSQL 16, development | the same commit, own databases |
| This plugin | `f12853e` (after), `25970ff` (before) | `f12853e` (after), `25970ff` (before) |
| Other plugins | none | 43 more, redmine_custom_workflows `36e2e03` and redmine_itil_priority `dbd8cce` among them; every commit in `edit-first-2026-12-18/combined-heads.tsv` |
| Data | `test/walkthrough/seed.rb` (synthetic), reseeded before every run | the same |

## Scenarios and results

Walk `test/walkthrough/08_edit_first.mjs`: through the menus and visible
controls only, typed addresses only to prove a refusal. 37 steps per run.

| Role | Scenario | Expected | Result |
| --- | --- | --- | --- |
| admin | E01 core's *Workflow*, for comparison | tabs, Role and Tracker preselected, Edit, no matrix | as expected |
| admin | E02 *Administration → Project workflows* | heading *Project workflows*, menu item current, Generic / first role / first tracker, no matrix | as expected, in every run |
| admin | E03–E06 pick Beta, Developer, Bug, Edit; reload; *Fields permissions*; Save | *Project workflows » Beta » Status transitions*, the selection kept by reload, tab and save | as expected |
| admin | E07–E09 *Summary*; a count; back | *Project workflows » Summary*; the edit screen with the count's selection | as expected |
| admin | E10–E14 the crumb, Copy, inventory, diagnostics, core's cross-link | every way back ends on the edit screen | as expected |
| manager (both permissions) | P01 *Projects → Alpha → Settings → Project-specific workflows* | Role and Tracker of Alpha, Edit, no matrix, *Summary* top right | as expected |
| manager | P02–P06 Edit; take over; switch tracker; permissions; switch role | the state box and actions above the matrix; the tab and the selection kept | as expected |
| manager | P07–P09 *Summary*; a role link; the crumb | *Settings » Project-specific workflows » Summary*; the edit screen; back on the tab | as expected |
| manager | P10 Gamma (no issue tracking) | no tab | as expected |
| viewer (view permission only) | V01–V03 tab, Edit, Summary | read-only matrix, no actions, the summary | as expected |
| reporter, outsider | R the tab; the summary's and the admin screen's addresses | no tab; 403 | as expected |
| *beheerder* (Dutch) | NL01–NL03 | *Instellingen » Projectspecifieke workflows » Samenvatting*, core's Dutch words | as expected |

Runs: standalone and combined, each in Chromium and Firefox at 1366 and 1024
(8 runs, 0 problems besides the confirmations the steps ask for and the 403s
the refusal steps ask for). Before: the two landings in both installations,
Chromium and Firefox at 1366, standalone also at 1024. Walk 06 (neighbours, combined, Chromium 1366):
ITIL priority's Impact and Urgency rows and *Custom workflows* beside
*Project-specific workflows*, unchanged. Walks 01, 02, 04 and 07, taught to
reach the per-tracker overview through *Summary*, ran to the end standalone.

## Look

Next to core's *Workflow* on the same installation (E01 against E02): the same
tabs, the same intro line, the selects on one line, Edit, the checkbox, the
contextual links top right. At 1024 both wrap *this tracker* onto a second line;
the plugin's five contextual links move above the heading on the administration
screen where core's three fit beside it. The project tab and matrix draw no
horizontal page scroll at either width.

## Findings

None inside the change. Outside it, for the record:

- The combined host's default data did not load at first: a neighbour's query
  filter asks `allowed_to?` before Redmine's built-in groups exist, the rake
  task prints *Default configuration data was not loaded* and still exits 0.
  Loaded by hand; see `docs/STATE.md`, *Traps met this session*.

## Evidence

`edit-first-2026-12-18/`: per installation the before shots (`*-before-*`), the
after shots of entry, key step and result in Chromium 1366 and Firefox 1024
(`*-after-*`), walk 06's Beta permissions shot, and the JSON log of every run.

## Addendum, same day: the two matrices as tabs on the landing

Jan answered the open choice with B: as core's `workflows/edit`, the *Status
transitions* and *Fields permissions* tabs are always there, *Status
transitions* selected on the landing, and *Fields permissions* carries the
current selection, none on the landing.

- Project tab: the two tabs above the selection; *Fields permissions* reopens
  the tab with `rule_type=permissions` (no new route) and Edit opens that
  matrix. The *Summary* link moved below the tabs: floated beside them it cut
  the tabs' rule short of the right edge (found in the walk, fixed, walked
  again).
- Administration: the tabs were already there; on the landing they no longer
  carry the preselected *Generic* (`project_id[]=global`).
- Both draw the tabs with `project_workflow_rules/_tabs`, which takes the
  project screens' URLs as locals; the project matrix head uses it too.

Walk 08 has five more steps (T01–T07): the admin landing's tabs, its *Fields
permissions* landing and Edit; the manager's tab, its *Fields permissions*
landing and Edit; the viewer's *Fields permissions* landing. 42 steps per run,
0 problems, no horizontal scroll: standalone Chromium 1366 and 1024 and Firefox
1366, combined Chromium and Firefox 1366. Evidence in
`edit-first-2026-12-18/tabs/`.
