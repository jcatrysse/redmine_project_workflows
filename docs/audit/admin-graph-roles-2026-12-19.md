# The administration links into a project, built from what the project offers — 2026-12-19

Jan, on his own installation, the day 8521f1d landed: *Administration → Project
workflows*, one project, Role = all (four roles), one tracker, *Status
transitions*. The screen offered *Workflow diagram*; the link named all four
roles, two of which have no member in that project, and the project's diagram
answered 404. Built on `fix/admin-graph-roles` from 8521f1d.

## Cause

The administration screen selects from every role and tracker of the
installation (`all` included). The project screens accept only what that
project offers — its trackers, and its roles with a member or a scope — and
answer 404 for anything else, on purpose (F05: a drawing must not silently
narrow a hand-typed selection). The links of 8521f1d copied the administration
selection into the project URL unchanged. The same class of fault, checked
link by link:

| Link | Selection | 8521f1d | Now |
| --- | --- | --- | --- |
| Project diagram | a role without a member in the project (alone or within `all`) | 404 | the link names only the roles the project offers; a note names the ones left out; no link and a note when none is left |
| Project diagram | a tracker the project has not enabled | 404 | no link, a note |
| Compare | a tracker the project has not enabled, with a scope still on it | 404 | no link, the same note |
| Compare | an archived project with its own workflow | 403 | no link (the diagram link already asked `allowed_to?`) |
| Compare | a role the project does not offer | not reachable: Compare needs a scope, and a scope puts the role on the project's list | unchanged, now also checked |
| Generic diagram | Role = all | 200 (both sides resolve against the same list) | unchanged, now proved |

## Scenarios, written before the walk

Seed: `test/walkthrough/seed.rb` (synthetic), now with *WT reviewer*: a role
that takes part in a workflow and is nobody's in any walkthrough project. *WT
Hub* is a tracker only Delta has enabled.

| Id | Role | Start | Steps | Expected |
| --- | --- | --- | --- | --- |
| A2 | admin | Administration | Project workflows; Generic, Developer, Bug, Edit; *Workflow diagram* | the generic diagram, HTTP 200 |
| A4, A5 | admin | the same | Beta, Developer, Bug, Edit; *Compare*; back; *Fields permissions*, *Compare* | both comparisons, HTTP 200 |
| A5b | admin | A5 | back; *Workflow diagram* | Beta's diagram for Developer, HTTP 200 |
| A10 | admin | Administration | Project workflows; Beta, Role *all*, Bug, Edit | *Workflow diagram* top right; below the selection a note naming the roles the diagram leaves out, WT reviewer among them |
| A10b | admin | A10 | *Workflow diagram* | Beta's diagram for the roles Beta offers, HTTP 200 |
| A11 | admin | Administration | Beta, WT reviewer, Bug, Edit | no *Workflow diagram*, no *Compare*; a note that none of the selected roles takes part in a workflow in Beta |
| A12 | admin | Administration | Beta, Developer, WT Hub, Edit | neither link; a note that WT Hub is not enabled in Beta |
| A13 | admin | Administration | Generic, Role *all*, Bug, Edit; *Workflow diagram* | the generic diagram, HTTP 200 |

Each in both installations, Chromium and Firefox; the rest of walk 09 runs
around them unchanged. Before: the same walk against 8521f1d, to see A10b
answer 404.

## Installations

| | Standalone | Combined |
| --- | --- | --- |
| Redmine | 7.0-stable-GEOxyz `d69b485`, PostgreSQL 16, development | the same commit, own databases |
| This plugin | `fix/admin-graph-roles` | the same; 8521f1d for the before run |
| Other plugins | none | 43 more, every commit in `admin-graph-roles-2026-12-19/combined-heads.tsv` |
| Data | `test/walkthrough/seed.rb` (synthetic), reseeded before every run | the same |

## Results

Walk 09 grew from 24 to 30 steps: A5b and A10-A13 are new, and A2, A4, A5,
A5b, A10b and A13 record the HTTP status of the page the click opened.

| Scenario | 8521f1d (combined, Chromium 1366) | After |
| --- | --- | --- |
| A2, A4, A5, A5b | 200 | 200 |
| A10 | *Workflow diagram* offered, no note | *Workflow diagram* offered; note: *The workflow diagram of Beta leaves out WT reviewer and Non member: no member of the project holds them and the project has no workflow of its own for them.* |
| A10b | **404** (the link named seven roles) | 200, Beta's diagram for Manager, Developer, Reporter, WT workflow manager and WT workflow viewer |
| A11 | *Workflow diagram* offered (a 404 behind it) | no link; note: *None of the selected roles is held by a member of Beta or has a workflow of its own there, so there is no workflow diagram.* |
| A12 | *Workflow diagram* offered (a 404 behind it) | no link; note: *WT Hub is not enabled in Beta, so there is no workflow diagram or comparison for it.* |
| A13 | 200 | 200 |

After: standalone and combined, Chromium and Firefox, 1366 and 1024 (8 runs, 30
steps each): every followed link 200, no horizontal scroll, no problems besides
the confirmation C5 asks for and the 403s C8 and A8 ask for.

## Findings during the work, fixed

- **The note first said the left-out roles "take part in no workflow".** Role
  = *all* includes Non member, whose workflow is in force on a public project,
  so that was false. Found by an independent review and visible in the first
  standalone runs; the three sentences now state the project screens' rule
  (no member holds the role, no workflow of its own for it).
- **At 1024 px *Workflow diagram* was outside the viewport.** Core's
  `.contextual` does not wrap; with the area's five links plus Diagram and
  Compare the row ran off the left of the page (A5b failed to click, in both
  browsers, both installations; `before/standalone-one-row-links-off-page-chromium-1024.png`).
  8521f1d has the same row, and its walk never clicked Diagram at 1024. The two
  links now sit in a second `div.contextual` that stacks under the first where
  there is no room.

## Outside the change, for the record

- With Role = *all* the note can list many roles on an installation with many;
  it lists them all, as a sentence, rather than truncating.
- The tracker sentence is shown even where no link would have been offered for
  another reason (an archived project); it is still true.

## Evidence

`admin-graph-roles-2026-12-19/`: `before/` the run on 8521f1d (combined,
Chromium 1366: A10, A10b's 404, A11, A12) and the one-row layout at 1024;
`after/` A2 and A10-A12 per installation in Chromium 1366 (PNG) and Firefox
1024 (JPG), and the JSON log of all eight runs.
