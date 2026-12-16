# UX, UI and workflow audit — 2026-12-16

An audit, not a change: no plugin code was touched. The plugin was used the way a
person uses it — starting on My page or in Administration and moving through the
visible controls — as every role that meets it, in two installations, two
browsers and three widths, and each screen was put next to the nearest native
Redmine page. Every finding below names the page, the steps, a screenshot, the
core page that does it right, the cause in the code, a fix with a size, and the
test that would have caught it.

What it changes is workflow rules, which are authorization. The first question
was therefore whether any screen promises a rule the issue form does not apply.
**It does not, in anything walked here**: 20 checks of the issue form, the
*Workflow for this issue* panel, the context menu and bulk edit against what the
screens had just been told, all equal, in Chromium and Firefox, in both
installations (section D). The findings are about finding things, getting back,
one destructive default, and screens that are harder to read than core's.

- [Setup](#setup)
- [Summary](#summary)
- [A. Administration: finding the area and getting back](#a-administration-finding-the-area-and-getting-back)
- [B. Administration: changing workflows](#b-administration-changing-workflows)
- [C. Project settings → Workflow](#c-project-settings--workflow)
- [D. The effect on issues](#d-the-effect-on-issues)
- [E. Beside the other GEOxyz plugins](#e-beside-the-other-geoxyz-plugins)
- [F. Rake tasks](#f-rake-tasks)
- [Open scenarios: product choices nobody made](#open-scenarios-product-choices-nobody-made)
- [Not walked, and why](#not-walked-and-why)
- [Proposals for a modern experience](#proposals-for-a-modern-experience)
- [Prioritised fix list](#prioritised-fix-list)

## Setup

| | Standalone | Combined |
|---|---|---|
| Redmine | 7.0-stable-GEOxyz `d69b485` (7.0.4.stable, Rails 8.1.4.1, Ruby 3.3.6) | the same `d69b485` |
| This plugin | `redmine70-migration` `b83a4ea` | `redmine70-migration` `b83a4ea` |
| Other plugins | none | 38 of the GEOxyz set on their `redmine70-migration` heads; four were not available to this audit (see *Not walked*) |
| Database | PostgreSQL 16, its own database | PostgreSQL 16, its own database |
| Mode | development | development |

Browsers: Chromium (Playwright 1243) and Firefox (Playwright 1543). Widths: 1366
(desktop), 1024 (narrow laptop), and 400 for the settings tab and the matrix.

| Walk | Standalone | Combined |
|---|---|---|
| 01 Administration | Chromium 1366, 1024; Firefox 1366 | Chromium 1366; Firefox 1366 |
| 02 Project settings | Chromium 1366, 1024 (+400 inside the walk); Firefox 1366, 1024 | Chromium 1366, 1024; Firefox 1366 |
| 03 Effect on issues | Chromium 1366, 1024; Firefox 1366, 1024 | Chromium 1366, 1024; Firefox 1366 |
| 04 Administration edits | Chromium 1366; Firefox 1366 | Chromium 1366 |
| 05 Rake tasks | shell | — (same code; not repeated on the shared host) |
| 06 Neighbours | — (needs the neighbours) | Chromium 1366; Firefox 1366 |
| 07 Diagram (hub shape, added for UX-25) | Chromium 1366, 1024; Firefox 1366, 1024 | Chromium 1366, 1024; Firefox 1366 |

Roles (seed `test/walkthrough/seed.rb`, synthetic data only): an administrator;
`wt-manager` (Manager + *WT workflow manager*, which holds *Manage the project's
workflow*); `wt-viewer` (*WT workflow viewer*: only *View the project's
workflow*); `wt-dev` (Developer); `wt-dual` (Developer and Reporter);
`wt-reporter` (Reporter); `wt-outsider` (no membership); `wt-beheerder` (as the
manager, language Dutch). Projects: Alpha with subproject Alpha Sub, Beta (starts
with its own workflow for Bug × Developer and an own empty one for Feature ×
Developer), Gamma (issue tracking off). Trackers Bug, Feature, Support; six
statuses; two issue custom fields; eleven issues in four statuses.

Screenshots: `docs/audit/ux-2026-12-16/`, named
`<install>-<walk>-<step>-<browser>-<width>`, PNG for Chromium 1366, JPEG for the
other runs. The repository keeps the screenshots this report cites and an
entry, key-step and result screenshot per walk and installation (Chromium 1366,
reduced to 256 colours); the walk regenerates the full set of about 500, which
the JSON logs name. Every run also left a JSON log there with, per step, the browser
title, heading, the menu item marked current, the flash, horizontal scroll and
browser errors. The walk: `test/walkthrough/` (README there).

Across every run: **no JavaScript error, no failed request and no horizontal page
scroll** on any page of the plugin (the only console lines are the 403s the
refusal steps ask for). Firefox and Chromium behaved the same on every step;
where a finding is visual it was seen in both.

## Summary

| Severity | Count |
|---|---|
| Blocker | 0 |
| Major | 6 |
| Minor | 16 |
| Proposal | 3 |

Every finding applies to both installations and both browsers unless it says
otherwise.

## A. Administration: finding the area and getting back

Scenario: the administrator logs in, opens Administration, looks for the project
workflows next to Redmine's own *Workflow*, visits every screen of the area by its
links and comes back. `01_admin.mjs`, steps A01–A20.

What works: the area is one admin menu entry with core's workflow icon; core's
*Workflow* edit screen links across (*Project workflows*); the summary, matrices
and copy screen carry the area's contextual menu and a `Project workflows » …`
heading; the two permissions sit under *Issue tracking* on the role form with
readable names.

### UX-01 Inventory and diagnostics do not mark the menu item current — minor

- **Page:** Administration → Project workflows → *Workflow inventory*, and *Project workflow diagnostics*.
- **Steps:** open either from the area's contextual menu.
- **Seen:** no admin menu item is highlighted (`adminMenuCurrent: null` in the log); on the summary, matrices and copy screen *Project workflows* is.
- **Screenshot:** `standalone-admin-A10-inventory-chromium-1366.png`, `standalone-admin-A11-diagnostics-chromium-1366.png`.
- **Core does it right:** Administration → Roles → *Permissions report* keeps *Roles and permissions* current.
- **Cause:** the admin layout marks the item named after the controller; `ProjectWorkflowInventoriesController` (`app/controllers/project_workflow_inventories_controller.rb:15`) and `ProjectWorkflowDiagnosticsController` (`app/controllers/project_workflow_diagnostics_controller.rb:14`) declare no `menu_item :project_workflow_rules`.
- **Fix (S):** `menu_item :project_workflow_rules` in both controllers.
- **Test:** a request spec asserting `#admin-menu a.selected` reads *Project workflows* on all six admin screens.

### UX-02 Inventory and diagnostics have no contextual menu — minor

- **Page:** the same two screens.
- **Seen:** the four other screens of the area carry *Copy · Summary · Workflow inventory · Project workflow diagnostics · Redmine's own workflow*; these two carry none, so from the inventory the way to the copy screen or to core's workflow is the admin menu again.
- **Screenshot:** `standalone-admin-A10-inventory-chromium-1366.png` against `standalone-admin-A12-copy-chromium-1366.png`.
- **Core does it right:** every screen of Administration → Workflow renders the same `workflows/_action_menu`.
- **Cause:** `app/views/project_workflow_inventories/index.html.erb` and `app/views/project_workflow_diagnostics/show.html.erb` do not render `project_workflow_rules/_action_menu` (which already supports leaving out the current screen, `_action_menu.html.erb:21`).
- **Fix (S):** render it with `current: :inventory` / `:diagnostics`.
- **Test:** a view spec per screen asserting the contextual links.

### UX-03 Diagnostics: the browser title names the page twice — minor

- **Seen:** `Project workflow diagnostics - Project workflows - Project workflow diagnostics - Redmine`.
- **Screenshot:** the title is in `diagnostics` step A11 of `admin-standalone-chromium-1366.json`.
- **Core does it right:** `Permissions report - Roles - Redmine`.
- **Cause:** `app/views/project_workflow_diagnostics/show.html.erb:13` calls `title [...]`, which already sets the HTML title, and `:155` adds `html_title(...)` again.
- **Fix (S):** drop line 155.
- **Test:** request spec on `<title>`.

### UX-04 The admin menu entry lands far from core's Workflow — minor (combined)

- **Seen:** standalone it is three lines below *Workflow*; in the combined installation it is the twentieth entry, between *Money* and *Reports*, thirteen lines below *Workflow*. An administrator looks next to *Workflow*.
- **Screenshot:** `combined-admin-A02-administration-chromium-1366.png`.
- **Core does it right:** core's own entries are grouped by subject.
- **Cause:** `init.rb:120`, `menu :admin_menu, :project_workflow_rules, …` with no position.
- **Fix (S):** `after: :workflows` on that call (the menu manager supports it on 5.1–7.0).
- **Test:** a spec asserting the item follows `:workflows` in `Redmine::MenuManager.items(:admin_menu)`.

### UX-05 Core's workflow summary has no way across — minor

- **Page:** Administration → Workflow → *Summary*.
- **Seen:** core's edit screen links to *Project workflows*; its summary, where an administrator counts rules, does not. The plugin's own summary is the screen that answers "per project".
- **Screenshot:** `standalone-admin-A04-core-summary-chromium-1366.png`.
- **Cause:** the cross-link is a Deface override on `workflows/_action_menu` (`lib/redmine_project_workflows/overrides/workflows_action_menu_cross_link.rb:33`), which core renders from the edit and permissions screens only; core's `workflows/index.html.erb` has no contextual block at all, only its `title` line.
- **Fix (S, but a sixth override):** an override inserting a contextual link before that title, with its assertion in `deface_overrides_spec.rb` (INV-9: the count lives in three places). Or accept it and say so in `docs/usage.md`.
- **Test:** the INV-9 spec pattern.

### UX-06 Picking one project on an admin matrix turns Administration into that project — major

- **Page:** Administration → Project workflows → a matrix, with one project in the selector (also every link from the inventory).
- **Steps:** summary → pick *Beta* → *Apply* → click a count.
- **Seen:** the header becomes *Beta*, the project menu (*Overview, Activity, Issues, Spent time, Wiki, Settings*) appears above an administration page, *Jump to a project* shows Beta, and the browser title becomes `Project workflows - Beta - Redmine`. With *Alpha Sub* the header even shows `Alpha » Alpha Sub`. A click on *Settings* there leaves Administration for the project. With two projects selected the page is Administration again, so the frame changes under the user with the selection.
- **Screenshot:** `standalone-admin-A08-matrix-from-count-chromium-1366.png`, `standalone-admin-edits-M08-save-inheriting-chromium-1366.png` (against `standalone-admin-edits-M03-row-no-chromium-1366.png`, two projects).
- **Core does it right:** no Administration page shows a project menu; core's own Workflow screens never set `@project`.
- **Cause:** `lib/redmine_project_workflows/workflow_selection.rb:72` sets `@project` for a one-project selection, and the comment there says it is meant to drive the layout; `self.main_menu = false` (`project_workflow_rules_controller.rb:31`) does not stop `display_main_menu?(@project)` when `@project` is set.
- **Fix (S–M):** keep the selected project in `@selected_projects` only and name it in the heading (`Project workflows » Beta » Status transitions`) instead of the layout.
- **Test:** request spec: one-project selection renders no `#main-menu` and the admin menu.

### UX-07 Diagnostics says something no longer true, in developers' words — minor

- **Seen:** "Redmine 7.0 is a version this plugin is tested against, **on every change**, with three databases." Since Jan's decision of 2026-10-07 CI runs only when started by hand. On this very host the plugin's own suite reports that core's `Issue#tracker=` changed under the plugin's copy (see *Pre-existing red tests*), while the page shows nothing but green ticks, because a "verified" version is not measured (ADR-002). The rest of the page lists permission symbols (`view_project_workflow_rules`), patch module names and Deface override names, values centred.
- **Screenshot:** `standalone-admin-A11-diagnostics-chromium-1366.png`.
- **Core does it right:** Administration → *Information*: short labels, plain values.
- **Cause:** `config/locales/en.yml:169` (`text_project_workflow_diagnostics_verified`, and its seven translations); `README.md:51` says the same ("all green before a change lands").
- **Fix (S):** reword to "Redmine 7.0 is a version this plugin is tested against" and the README to "CI, started by hand". Touches Jan's decision of 2026-10-07 only by describing it. Measuring a verified version too is ADR-002's call, see *Open scenarios*.
- **Test:** none useful beyond the locale parity spec; the drift itself is caught by `core_drift_spec`.

### UX-08 Plugin settings: labels wrap and read like sentences — minor

- **Page:** Administration → Plugins → *Configure*.
- **Seen:** "Ask before a row or column action changes / more than" wraps under its own label; each help text is three lines. All five fields read well once understood, but the page is the densest settings page on the installation.
- **Screenshot:** `standalone-admin-A18-settings-chromium-1366.png`.
- **Core does it right:** Administration → Settings → *Issue tracking*: short labels, the unit in the field's `em.info`.
- **Cause:** `config/locales/en.yml:81–87` (labels and help texts).
- **Fix (S):** labels like "Confirm row or column changes above" with "rules" after the field; help texts to one line.
- **Test:** none; a review item.

## B. Administration: changing workflows

Scenario: the administrator copies a project's workflow, edits a matrix over two
projects with the row actions and Undo, gives a project its own workflow from the
matrix and hands it back. `04_admin_edits.mjs`.

What works: the multi-project matrix shows a disagreeing cell as *(No change)*
and says how many workflows one cell stands for; the row action changed one cell
and two rules and *Undo* put it back; *Give own workflow* and *Return to the
generic workflow* confirm first and report in a flash.

### UX-09 The copy screen copies onto the generic workflow by default, without a word — major

- **Page:** Administration → Project workflows → *Copy*.
- **Steps:** source tracker *Bug*, role *Developer*, project *Beta*; target tracker *Support*, role *WT workflow viewer*; leave the target project as the screen offers it; *Copy*.
- **Seen:** the target project is preselected as *Generic*. *Copy* asks nothing and says *Successful update.* The generic workflow of Support × WT workflow viewer now holds Beta's five project rules (verified in the database: `[[0,1],[1,2],[2,3],[2,4],[4,2]]`), and with it every project that follows the generic workflow for that combination. The flash does not say what was copied where; the source half of the form says *Beta*, which reads as "this is about Beta".
- **Screenshot:** `standalone-admin-edits-C01-copy-filled-chromium-1366.png`, `standalone-admin-edits-C02-copy-done-chromium-1366.png`.
- **Core does it right:** core's own copy screen has no project dimension, so its target is always the generic workflow and the administrator knows it; the plugin's *Give own workflow* and *Return* actions confirm with a count.
- **Cause:** `app/views/project_workflow_rules/_copy_project_selector.html.erb` (`default_global`), `copy.html.erb` (target selector), and the flash in `lib/redmine_project_workflows/copy_scopes.rb:63` (`notice_successful_update`).
- **Decision touched:** the preselection is Jan's **C01 (B), 2026-08-26**: "makes the destructive default the visible one". The missing confirmation and the silent flash are not part of that decision.
- **Fix (M):** keep C01, and (1) a `data-confirm` on *Copy* when the target includes *Generic*, naming the number of projects that follow it for the target pairs, and (2) a flash naming source and target ("Copied Beta · Bug · Developer to the generic workflow of Support · WT workflow viewer"). Alternatively reopen C01 with option A (no preselection, refuse an empty target).
- **Test:** a system spec: copy with the default target shows a confirmation naming *Generic*; the flash names the target.

### UX-10 An admin matrix shows a workflow that follows the generic one as an empty, editable grid — major

- **Page:** an administration matrix with a selection that follows the generic workflow (*Alpha Sub*, Bug × Developer).
- **Steps:** select it, tick a box, *Save*.
- **Seen:** every checkbox is enabled and unticked, as if the project allowed nothing. A sentence in the box above says the combination "appears empty, and saving will not change it". After *Save*: a warning "1 combination … still follows the generic workflow and was not changed", the ticked box gone. The project's own tab shows the same combination as the generic rules, read-only (`standalone-project-P03-readonly-generic-chromium-1366.png`), so the two screens disagree about what the project allows.
- **Screenshot:** `standalone-admin-edits-M05-alpha-sub-chromium-1366.png`, `standalone-admin-edits-M08-save-inheriting-chromium-1366.png`.
- **Core does it right:** a cell that cannot be changed is a disabled checkbox (core's own matrix, and the plugin's project tab).
- **Cause:** `app/views/project_workflow_rules/edit.html.erb:47` renders core's `workflows/_form` with the selection's own rows, which are none.
- **Decision touched:** the autonomous decision of 2026-08-26 (review-fix session), "A matrix save never creates a scope", which considered option C (render the generic read-only) and shipped A with a sentence. It is not one of Jan's.
- **Fix (M):** for a selection where *every* combination follows the generic workflow, render the generic rules disabled, as the project tab does; keep today's grid and sentence for a mixed selection.
- **Test:** a system spec: an all-inheriting selection renders no enabled checkbox and shows the generic rules.

### UX-11 Matrix headings and titles do not say which matrix — minor

- **Seen:** both matrices have the heading *Project workflows* and the title `Project workflows - Redmine` (or `- Beta -`), while the summary, inventory and copy screen have `Project workflows » …`. A browser history of ten matrices is ten identical lines.
- **Screenshot:** `standalone-admin-A08-matrix-from-count-chromium-1366.png`.
- **Core does it right:** core's matrices are no better (*Workflow*), but the plugin's own other screens are.
- **Cause:** `app/views/project_workflow_rules/edit.html.erb:3`, `permissions.html.erb:3`.
- **Fix (S):** `title [l(:label_project_workflow_rules), project_workflow_rules_path], l(:label_status_transitions)` (and *Fields permissions*).
- **Test:** request spec on `<title>` and `h2`.

### UX-12 Row and column actions crowd every header — minor

- **Seen:** `Yes No (No change)` beside every status in both directions; at 1366 *In Progress Yes No (No / change)* already wraps mid-label, at 1024 every column header takes two or three lines. On a single-project matrix the actions are `Yes No`, beside core's own check-all tick, which does the same thing.
- **Screenshot:** `standalone-admin-edits-M03-row-no-chromium-1366.png`, `standalone-project-P20-matrix-1024-chromium-1366.png`.
- **Core does it right:** one check-all toggle per row and column.
- **Cause:** the Deface overrides in `lib/redmine_project_workflows/overrides/workflows_form_bulk_actions.rb` (row and column), labels from `label_project_workflow_bulk_row/column`.
- **Decision touched:** Jan's 2026-08-26 "Row and column actions Yes / No / Unchanged". The finding is about the presentation, not the feature.
- **Fix (M):** one small menu per header (core's `…` drop-down idiom, as on the issue list) holding the three actions; nothing on a single-workflow matrix where core's toggle already does it.
- **Test:** a system spec at 1024 px: no header wraps inside a label.

## C. Project settings → Workflow

Scenario: the manager of Alpha opens Settings → Workflow, looks at Bug × Developer
before taking it over, gives it an own workflow as a copy, makes it stricter
(removes New → Resolved), gives it own field permissions (Due date read-only and
*WT Customer ref* required for New), compares, opens the diagram, tries the empty
workflow and goes back to generic, saves without a change. The viewer reads, the
others are refused, the Dutch manager does the same in Dutch. `02_project.mjs`.

What works: the tab exists only for the two permissions and only with issue
tracking on (Gamma has none); the viewer sees states and counts with no actions,
the matrix read-only, and a PATCH is refused (403); Developer, Reporter and
non-member get no tab, and the typed address answers 403; every action confirms
and reports in a flash; a combination not taken over shows the generic rules
read-only, which is exactly what a manager needs before deciding; the subproject
follows the generic workflow, nothing inherited; Dutch is complete on every
screen walked.

### UX-13 The Workflow tab is a wall of identical links — major

- **Page:** Project → Settings → *Workflow*.
- **Seen:** one row per tracker × role (15 in Alpha: 3 trackers × 5 roles), and in each row two centred cells of three to five lines: the count, the state, *Workflow diagram*, and *Give own workflow (copy of the generic one) | Give own empty workflow*. Thirty copies of the same pair of long links on one page; the one row that differs (Bug × Developer, *Own workflow*) is found by reading. An installation with 8 trackers and 6 roles has 48 rows. At 400 px each cell is eight lines and the second column is cut off inside its scroll box.
- **Screenshot:** `standalone-project-P02-tab-chromium-1366.png`, `standalone-project-P05-enabled-copy-chromium-1366.png`, `standalone-project-P19-tab-400-chromium-1366.png`, Dutch `standalone-project-NL01-tab-chromium-1366.png`.
- **Core does it right:** Settings → *Members* and *Versions*: one line per item, text left, the actions as icons at the right of the row.
- **Cause:** `app/views/project_workflows/_settings_tab.html.erb:46–90` (every action rendered in every cell) and `_scope_actions.html.erb`.
- **Decision touched:** Jan's "Enabling a scope: operator chooses; copy of the generic workflow preselected" (2026-08-26) — the choice stays, its place changes.
- **Fix (M):** group the table by tracker (core's grouped issue list idiom) or give the state its own column; one line per combination; the take-over and give-back actions inside the matrix head only (where they already are, `_matrix_header.html.erb`), with the tracker × role name as the link into it. The tab becomes the overview it is described as.
- **Test:** a view spec asserting the tab renders no more than one action link per row; a system screenshot diff at 1366.

### UX-14 The way into a matrix is the rule count — minor

- **Seen:** the only link into a combination is its number, `0` for every combination that follows the generic workflow. A `0` reads as "nothing here"; it opens the generic rules. The usage guide has to say "click the number".
- **Screenshot:** `standalone-project-P02-tab-chromium-1366.png`.
- **Core does it right:** core's workflow summary uses counts as links too, but there the number is the whole content of a grid cell; in a list core links the name (Members, Versions, Issue categories).
- **Cause:** `app/helpers/project_workflows_helper.rb:289–293` (`project_workflow_own_count_link`).
- **Fix (S):** link the tracker × role name (or an explicit *Open*); keep the count as text. Part of UX-13.
- **Test:** view spec: the row's name is a link to the matrix.

### UX-15 Matrix, comparison and diagram pages: no breadcrumb, one title for all — minor

- **Seen:** headings *Workflow*, *Workflow comparison*, *Workflow diagram*; browser title `Workflow - Alpha - Redmine` for every one of the up to 2 × trackers × roles matrices; the way back is a *Settings* link in the contextual menu. The comparison has no link to the diagram and the diagram none to the comparison.
- **Screenshot:** `standalone-project-P07-saved-chromium-1366.png`, `standalone-project-P11-compare-chromium-1366.png`, `standalone-project-P12-graph-chromium-1366.png`.
- **Core does it right:** core's project-level forms are no better (a version form says *Version*), but core's administration pages name section and item (`Roles » Developer`, title `Developer - Roles - Redmine`), and so do the plugin's own administration screens.
- **Cause:** `app/views/project_workflows/_matrix_header.html.erb:19` (`title l(:label_workflow)`), `compare.html.erb:15–24`, `graph.html.erb:30–34`.
- **Fix (S):** `title [l(:label_settings), settings_project_path(@project, tab: 'project_workflows')], l(:label_workflow), "#{@tracker} · #{@role}"`; the same three links (matrix, compare, diagram) in every contextual menu.
- **Test:** request spec on `h2` and `<title>`.

### UX-16 The diagram's edges cross its "cannot be reached" line — minor

- **Seen:** the edge Resolved → Closed dips below the dotted line that separates the statuses a new issue cannot reach, so a reader of the legend ("Statuses below the dotted line cannot be reached") sees an arrow live in the unreachable band.
- **Screenshot:** `standalone-project-P12-graph-chromium-1366.png`.
- **Cause:** the layout routes edges without regard to the band (`lib/redmine_project_workflows/services/workflow_graph_layout.rb`).
- **Fix (S–M):** clamp edge control points above the separator, or draw the band as a labelled box behind its statuses only.
- **Test:** a layout unit test: no control point of an edge between reachable statuses lies below the separator.

### UX-25 The workflow diagram is unreadable on a hub-shaped workflow — major

Added after the first round, from a report on a production workflow; reproduced
with synthetic names (`seed.rb`, project *Delta*, tracker *WT Hub*, role
Developer, 31 rules) and walked by `07_diagram.mjs`.

- **Page:** Project → Settings → Workflow → *Workflow diagram* on WT Hub × Developer.
- **Shape:** New issue → New; New → In Review, Active; In Review → Active, Side 1, Side 2; **Active is a hub**: Active ⇄ Side 1…6 in both directions, every Side → Closed; Active ⇄ Assigned, Assigned → Closed, Active → Closed; Closed → Reopened, Reopened → Closed, Reopened → Active.
- **Seen**, identical in Chromium and Firefox and in both installations (the layout is computed on the server): the six side statuses stacked in one column right of Active; every return Side *i* → Active is its own curve that leaves the bottom of its box, bows under the next box and crosses it on the way to the bottom of Active; the arrowheads into Active and into Closed land on the same points, so they cannot be told apart; each two-way pair is two separate curves; lines run through boxes, which are drawn hollow; Closed and Reopened sit far down-right with a large empty area to the left; Reopened → Active is a long arc under everything. At 1366 px the 1420 px drawing does not fit and Reopened is cut off at the right of its scroll box; at 1024 px Closed and Reopened are both outside the visible part, with nothing saying there is more.
- **Measured** on the drawn SVG (`diagram-*.json`, step D02): 31 arrows, 13 boxes; **22 of the 31 arrowheads share an end point with another, 8 on a single point**; 5 arrows pass through a box they do not belong to (In Review → Side 1 through Active, Active → Closed through Side 5 and Side 6, Assigned → Active through Side 1, Reopened → Active through Side 4); **8 two-way pairs drawn as 16 curves**; the boxes cover 9 % of the drawing.
- **Not folded:** the page folds a workflow that permits nearly everything (`workflow_graph_query.rb:129–137`, 90 % of all possible moves among at least 4 statuses); this one has 31 of 132 possible moves, so it is drawn straight away.
- **Screenshots:** `standalone-diagram-D04-drawing-chromium-1366.png` (the whole SVG), `standalone-diagram-D03-figure-chromium-1366.png` (what the scroll box shows at 1366), `standalone-diagram-D02-diagram-chromium-1366.png` (the page), `standalone-diagram-D02-diagram-firefox-1366.jpg`, `standalone-diagram-D02-diagram-firefox-1024.jpg`, `combined-diagram-D02-diagram-chromium-1366.png`; the SVG itself in `standalone-diagram-D04-drawing.svg`.
- **Core does it right:** core has no diagram; the nearest native view is its own workflow grid, a status × status matrix, which stays readable at any density (and the page's own table under the drawing is correct and readable here).
- **Cause in the code**, `lib/redmine_project_workflows/services/`:
  - *Layers:* `workflow_graph_ranking.rb:137` (`assign_layers`, longest path) puts every successor of Active that has no other forward predecessor in the same layer, so the six side statuses and Assigned form one column of seven; `order_rows` (`:179`, median sweeps) only orders within it.
  - *Return arcs:* an edge is "back" when it closes a cycle, joins the band or points leftwards (`workflow_graph_layout.rb:290–292`), and every back edge is drawn by `bow_points` (`:329–334`): down out of the bottom centre of the source, across at a depth of `BOW_DEPTH + span × BOW_STEP` (`:53–54`, 26 + 9 px per layer) below the lower of the two boxes, and up into the bottom centre of the target. The depth knows nothing about the boxes it passes, so with `ROW_GAP` 26 (`:39`) the bow of Side *i* runs through the space of Side *i*+1. Every bow into Active ends on the same point.
  - *Ports:* forward edges leave the right-middle of the source and arrive at the left-middle of the target (`forward_points`, `:316–317`); there is no spreading of several edges over a side, so the arrows into Closed (from six sides, Active, Assigned and Reopened) converge on two points.
  - *Two-way pairs and bundling:* `route` (`:270–287`) handles each edge on its own; nothing pairs A → B with B → A or bundles parallel edges. The straightening pass (`:226`) lets only forward edges pull, by design.
  - *Drawing:* the edges group is drawn before the nodes and every box is `fill="none"` (`app/views/project_workflows/_graph_svg.html.erb:56`, `:87–89`), so a line under a box is seen through it. The SVG has its natural width inside `div.autoscroll` (`:27–28`), with no fit-to-width.
- **Why the specs and e2e did not catch it:** `spec/services/workflow_graph_layout_spec.rb` asserts structural properties — layers of a chain, a single cycle, the band, the extent, determinism, integer path data, one routing rule each — on graphs of three to five statuses; no example has a node with more than two neighbours, and no example asserts a readability property (no edge through a box it does not touch, distinct arrival points, one line per two-way pair, a width limit). `test/e2e/diagram.mjs` draws a five-arrow chain and checks that Redmine's default everything-to-everything workflow is folded. This walk's own first seed had the same blind spot: its largest drawing was the six-status Bug workflow (UX-16 is the small version of this).
- **Options:**
  - **(a) Improve the plugin's own layout — M to L, about 300–500 lines with specs.** One line with an arrowhead at each end for a two-way pair (half the curves here); ports spread over a box side, ordered by the other end's position, so arrowheads land apart; return arcs routed in the gap beside a column or below the layer, with a check against every box in between instead of a fixed depth; boxes filled and drawn above the edges; a column of more than four siblings split in two; the SVG scaled down to the content width with a "full size" link. Keeps everything the WP9 design chose: server-side, deterministic, integer, no JavaScript, no dependency, the existing spec style. Cost: still a home-grown heuristic, and every new shape can find a new weakness.
  - **(b) A proven layout engine, vendored.** *ELK* (`elkjs` 0.12.2, licence EPL-2.0 OR GPL-3.0-or-later, so usable under this plugin's GPL-3.0; `lib/elk.bundled.js` 1.6 MB) has ports, orthogonal edge routing and a layered algorithm built for exactly this; *dagre* (`@dagrejs/dagre` 3.1.5, MIT, `dist/dagre.min.js` 51 KB, maintained again since 2026) does layering, crossing reduction and routes reversed edges through the layers, but has no ports or orthogonal routing (releases again in 2026 after a long pause). Both run in the browser, so the plugin would ship its first layout JavaScript as an asset (works offline, no CDN), draw the SVG client-side from the data it already computes, and lose the server-side determinism the WP9 specs pin. Graphviz (`@viz-js/viz` 3.32, MIT wrapper around Graphviz, which is EPL; 1.2 MB WebAssembly, or the `dot` binary on the server as a host dependency) gives the best-known drawings but carries the licence question and a dependency outside Ruby. Size: M for dagre, M–L for ELK.
  - **(c) A different presentation for dense or hub-shaped workflows — S to M.** Above a threshold (for instance a status with more than six neighbours, or more than 25 arrows), open on the table the page already has, grouped by current status, or on a read-only status × status grid like core's own matrix, with the drawing behind *Show the diagram anyway* as the dense case already is. Optionally a per-status view: pick a status, see what leads in and out, which is the issue panel's local view (Jan's WP8 decision C, 2026-08-26). No dependency; the drawing stays as it is.
- **Recommendation:** (c) first, because it is small and makes the page useful today on exactly the workflows that fail, and the threshold rule already exists for the dense case; then the part of (a) that removes most of the noise for the least code — two-way pairs as one line, spread ports, filled boxes above the edges, fit to width — which would turn the 16 curves of the two-way pairs into 8 here and give the 22 arrowheads that now share a point places of their own. (b) only if Jan wants the diagram to become a product of its own: ELK is the one engine that solves ports and routing, and it costs a 1.6 MB asset and the WP9 determinism.
- **Test that would have caught it:** a layout spec over this hub shape asserting that no edge passes through a box it does not touch, that no two arrowheads share a point, that a two-way pair is one path, and that the drawing fits in the content width or says it does not; the shape is in `test/walkthrough/seed.rb`.

### UX-17 Field permissions with two roles are explained nowhere — proposal

- **Seen:** `wt-dual` (Developer + Reporter) in Beta can edit *Due date* although Beta's Developer matrix says *Read-only*: core makes a field read-only only when every role says so. Correct, core's rule, and the plugin applies it exactly; but nothing on the matrix or the panel says it, while the panel does explain the union for transitions.
- **Screenshot:** `standalone-effect-E10-dual-chromium-1366.png`.
- **Fix (S):** one sentence on the field-permissions matrix head ("A user with several roles: a field is read-only only if every role makes it read-only, required if any role does").
- **Test:** none needed.

## D. The effect on issues

Scenario: as each role, open, edit and bulk-edit issues, use the context menu,
change tracker and role, and compare with what the screens were told.
`03_effect.mjs`, which records each comparison in
`effect-checks-<install>-<browser>-<width>.json`.

| Check | Result |
|---|---|
| Beta, Bug, New, Developer (own: New → In Progress): status list | New, In Progress — as configured |
| the same: Due date read-only | no input — as configured |
| the panel lists exactly the targets the list offers | yes |
| choosing *In Progress* makes *WT Customer ref* required | yes; *Submit* refused "Wt customer ref cannot be blank" with the input kept |
| Beta, Bug, In Progress | In Progress, Resolved, Feedback — as configured |
| tracker change Support → Bug on an existing issue | the list switches to Beta's Bug rules; Due date read-only |
| new issue, Bug, in Beta | New only (the own *New issue* rule) |
| context menu, one New Bug | *In Progress*, current status disabled |
| context menu, a New and an In Progress Bug | only what both may do (*In Progress*) |
| bulk edit of both | Status *(No change)* / In Progress; no Due date field |
| `wt-dual`, Developer own + Reporter generic | New, In Progress, Closed; the panel names both roles and both states, and its targets equal the list |
| own empty workflow (Feature × Developer) | status as plain text, the panel icon beside it, the panel says "permits no change of status from here" |
| Alpha, after the manager's changes in walk 2 | Resolved gone from New; Due date read-only; *WT Customer ref* required |
| Alpha Sub (subproject) | generic: Resolved offered, Due date editable — nothing inherited |
| role change Developer → WT workflow manager by the project manager | the next form shows that role's generic rules |

20/20 in every run (Chromium and Firefox, 1366 and 1024, both installations).

### UX-18 The panel's only entry is an unlabelled 16-pixel icon — major

- **Page:** the issue form, next to *Status*.
- **Seen:** *Workflow for this issue* is reached by a workflow icon with only a `title` tooltip: no text, no tooltip on a touch screen. The case the panel exists for, an own empty workflow, renders the status as plain text, and the icon then sits between the label and the value, reading as decoration. README and usage guide call it a link named *Workflow for this issue*; a person who has not read them does not find it.
- **Screenshot:** `standalone-effect-E12-own-empty-chromium-1366.png`, the panel open `standalone-effect-E13-own-empty-panel-chromium-1366.png`.
- **Core does it right:** core's own status help (the `?` beside the status) is icon-only too, but it is an addition to a working control; here the icon is the only explanation of a control that is gone.
- **Cause:** `app/helpers/project_workflow_maps_helper.rb:50–52` (`class: 'icon-only …'`).
- **Fix (S):** keep the icon beside a select; when the status is plain text, render the link with its label ("Why can't I change the status?" or *Workflow for this issue*).
- **Test:** system spec: on an own-empty workflow the form shows a link with visible text.

### UX-19 The panel is silent about field rules — proposal

- **Seen:** a refused save ("Wt customer ref cannot be blank", after choosing *In Progress*) or a field that is simply absent (Due date read-only) has no explanation anywhere on the form; the panel covers transitions only.
- **Screenshot:** `standalone-effect-E03-save-without-cf-chromium-1366.png`.
- **Fix (M):** a third section in the panel: the fields this status makes read-only or required for your roles. Same data the comparison screen already reads.
- **Test:** request spec on the panel for a status with field rules.

## E. Beside the other GEOxyz plugins

Combined installation, `06_neighbours.mjs` and walks 01–04 run there.

What works: every screen of walks 01–04 behaves as standalone, with the same
results for all 20 effect checks; no JavaScript error with 38 neighbours loaded;
the context menu and bulk edit offer exactly the plugin's statuses beside the
other plugins' items; *Impact* and *Urgency* (redmine_itil_priority) appear on
core's Fields permissions, as Jan decided on 2026-10-07 (q3), and on the plugin's
own matrices.

### UX-20 Two settings tabs called "Workflow" and "Custom workflows" — minor (combined)

- **Page:** Project → Settings, with redmine_custom_workflows installed.
- **Seen:** *… Custom workflows · ITIL priority · Workflow*. Two tabs about workflows, one of them Redmine's (status transitions and field permissions), the other scripts. The walk's own first version clicked *Custom workflows* when it looked for *Workflow*: a person scanning for the word does the same.
- **Screenshot:** `combined-neighbours-N07-settings-tabs-chromium-1366.png`.
- **Cause:** the tab label `label_workflow` (`lib/redmine_project_workflows/patches/projects_helper_patch.rb`).
- **Fix (S):** a label that says what it governs, e.g. *Issue workflow* / *Statusworkflow*; leave core's own *Workflow* wording elsewhere.
- **Test:** none; a naming decision (see *Open scenarios*).

### UX-21 A generic Impact or Urgency rule stops applying where a project runs its own field permissions — minor (combined)

- **Steps:** core's Workflow → Fields permissions, Bug × Developer: *Impact* required for New (the screen allows it since q3). Turn ITIL priority on in Alpha Sub and Beta. As Developer, edit a New Bug in each.
- **Seen:** Alpha Sub (follows generic): Impact required. Beta (own field permissions since before the rule was set): Impact optional. This is INV-5 working as designed (a scope replaces). Beta's own matrix lists Impact and Urgency, so its manager can set them, and Beta's comparison says it outright (*New · Impact · Required · Only in the generic workflow*). What is missing is the other direction: the administrator who sets the generic rule on core's screen is told nothing about the projects it does not reach.
- **Screenshot:** `combined-neighbours-N03-alpha-sub-chromium-1366.png`, `combined-neighbours-N04-beta-chromium-1366.png`, `combined-neighbours-N06-compare-firefox-1366.jpg`.
- **Fix (S):** after a generic save, a flash line from the plugin: "N projects run their own field permissions for these trackers and roles and are not affected", linking to the inventory filtered on them. Same for transitions.
- **Test:** request spec on core's `update_permissions` with one project scope present.

## F. Rake tasks

Run as an administrator would, transcripts in `docs/audit/ux-2026-12-16/rake-standalone-*.txt`
(`05_rake.sh`). Install, backup, restore, deduplicate, uninstall (refused without
`CONFIRM=yes` and without `FILE=`, then for real), reinstall and restore: every
step did what it said, the uninstall lists what it will discard before it does
it, and ends with the exact restore command. The round trip restored all 5
project workflows and 26 rules.

### UX-22 A refused backup prints a stack trace — minor

- **Seen:** `backup FILE=…` on an existing file: `rake aborted! RedmineProjectWorkflows::Services::WorkflowBackup::Error: … already exists; pass FORCE=1 to overwrite it` followed by a backtrace. A missing `FILE=` or `CONFIRM=yes` gets one clean line instead.
- **Transcript:** `rake-standalone-05-backup-again.txt` against `rake-standalone-03-backup-no-file.txt`.
- **Cause:** `lib/redmine_project_workflows/services/workflow_backup.rb:124` raises; `lib/tasks/redmine_project_workflows.rake:13` does not rescue it the way `Tasks.required_file` aborts.
- **Fix (S):** rescue `WorkflowBackup::Error` in the task and `abort` with its message.
- **Test:** `spec/rake_tasks_spec.rb`: the task exits non-zero with one line, no backtrace.

### UX-23 Task descriptions carry internal references — minor

- **Seen:** `rake -T`: "Delete exact duplicate rows from the workflows table (see external F06)". An administrator has no "external F06". The uninstall's final line does not mention restarting Redmine.
- **Transcript:** `rake-standalone-01-list.txt`, `rake-standalone-10-uninstall.txt`.
- **Cause:** `lib/tasks/redmine_project_workflows.rake:4`; `lib/redmine_project_workflows/tasks.rb:72`.
- **Fix (S):** "…left by an older version of this plugin; safe to run at any time"; add "Restart Redmine" to the uninstall's last line.
- **Test:** none.

### UX-24 A save that changes nothing says "Successful update" on the project matrix — proposal

- **Seen:** opening Bug × Developer and pressing *Save* without a change: *Successful update.* `docs/gotchas.md` says "A save that changes nothing says so", which is true of the administration matrices with *(No change)* cells, not of the project matrix, whose every cell is always submitted.
- **Screenshot:** `standalone-project-P16-save-unchanged-chromium-1366.png`.
- **Fix (S):** narrow the gotcha's sentence to the administration matrices; or compare before and after and say "Nothing changed".
- **Test:** none for the wording; a request spec if the behaviour changes.

## Open scenarios: product choices nobody made

1. **Should the copy screen confirm before it writes to the generic workflow** (UX-09)? Jan chose the visible preselection (C01, B); a confirmation is a separate choice.
2. **What should the settings tab be called next to redmine_custom_workflows** (UX-20)? *Workflow* is core's word; *Custom workflows* is the neighbour's.
3. **Should a "verified" Redmine still be measured on the diagnostics page** (UX-07)? ADR-002 says no; this host shows why one might want it: the suite sees core drift the page does not.
4. **Should the administration matrices render an all-inheriting selection read-only** (UX-10)? Decided autonomously (option A) on 2026-08-26 with C considered; it is a user-visible choice and deserves Jan's.

## Not walked, and why

- **Four private plugins were not in the combined installation**: redmine_contacts (and therefore redmine_contacts_helpdesk, which requires it), redmine_tags, redmine_zenedit and redmine_agile. Access to those repositories was refused to this session. redmine_agile in particular extends the issue form and the context menu, so the interplay with it is **not verified**. The combined installation is otherwise the full GEOxyz plugin set.
- **Deleting an issue status** used by a project's workflow (the warning in `docs/gotchas.md`): not walked; it deletes data shared by every project on the host, and the existing `test/e2e/admin_tools.mjs` covers the screen.
- **Copy project** with the *Project workflows (N)* box: covered by `test/e2e/copy_workflows.mjs`; not repeated.
- **Upgrade from 0.0.3**: the rake transcripts cover install, uninstall and reinstall on the current version only; CI's `dev/check-release-upgrade.sh` covers the upgrade.
- **Phone width (400)** was walked for the settings tab and the matrix only. They are not phone pages; the issue form at 400 is core's own.

## Pre-existing red tests (not UX, on the base too)

The plugin's suite on this host, base `b83a4ea` and head of this branch alike:
**1386 examples, 2 failures, 2 pending**. The two failures are
`spec/compatibility_spec.rb:116` and `spec/upstream/core_drift_spec.rb:103`: core's
`Issue#tracker=` on 7.0-stable-GEOxyz `d69b485` now starts with
`@invalid_tracker_id = nil` (Redmine's backport of r25650, #44811), which the
plugin's copy in `lib/redmine_project_workflows/patches/issue_patch.rb:73` does
not have. The two pending are the redmine_itil_priority examples, which skip
without that plugin.

## Proposals for a modern experience

Within Redmine's own look, no new styling:

- **The tab as an overview, the matrix as the place to act** (UX-13, UX-14): one line per combination, the name as the link, the state as a label; actions where the matrix already has them.
- **One action menu per header** instead of three words beside every status (UX-12), using core's `…` drop-down.
- **The panel as the form's explanation** (UX-18, UX-19): a labelled link where the status cannot be chosen, and the field rules of the current status.
- **Say who else is affected after a generic change** (UX-21): one flash line and a link to the filtered inventory.
- **A diagram that chooses its form** (UX-25): the table or a grid when the workflow is hub-shaped or dense, the drawing when it helps, one line per two-way move.
- **Breadcrumbs everywhere** (UX-11, UX-15): every screen names its section, its item and its parent, in the heading and in the browser title.

## Prioritised fix list

| # | Finding | Severity | Size | Why this order |
|---|---|---|---|---|
| 1 | UX-09 copy onto the generic workflow without confirmation or a clear flash | major | M | the one path in the audit where a default changes every inheriting project |
| 2 | UX-10 all-inheriting admin matrix shown empty and editable | major | M | two screens disagree about what a project allows |
| 3 | UX-06 one-project admin matrix switches into the project frame | major | S–M | the user is moved out of Administration by a selector |
| 4 | UX-18 panel entry unlabelled where the status is plain text | major | S | the only explanation of an own empty workflow is undiscoverable |
| 5 | UX-13 + UX-14 the Workflow tab | major + minor | M | the daily screen of a project manager |
| 5b | UX-25 the diagram on a hub-shaped workflow: option (c), then the cheap part of (a) | major | S, then M | reported from production; the page is unusable there today |
| 6 | UX-01, UX-02, UX-03, UX-11, UX-15 menus, contextual links, titles | minor | S each | getting back; cheap |
| 7 | UX-04 admin menu position | minor | S | one keyword |
| 8 | UX-12 header actions | minor | M | presentation of a decided feature |
| 9 | UX-07, UX-08, UX-22, UX-23, UX-24 words and output | minor / proposal | S | copy only |
| 10 | UX-05, UX-16, UX-20, UX-21 | minor | S–M | after the questions in *Open scenarios* are answered |
| 11 | UX-17, UX-19 | proposal | S–M | explanations beyond core |
