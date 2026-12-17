# UX fix round 1 — 2026-12-17

The fixes for `docs/audit/ux-walkthrough-2026-12-16.md`, on branch
`fix/ux-round1` (from `audit/ux-walkthrough-2026-12` 99c4aa0, with
`fix/core-drift-tracker` e2bde17 merged in as 6ad0998). Every major and every
minor finding is fixed; of the three proposals, UX-17 is built, UX-24 is narrowed
in the documentation, UX-19 is left. Jan's decisions of 2026-12-16/17 are built as
he made them and recorded in `docs/DECISIONS.md`.

- [Jan's decisions](#jans-decisions)
- [Every finding](#every-finding)
- [The diagram, measured](#the-diagram-measured)
- [Tests: what was replaced, and red on the old code](#tests-what-was-replaced-and-red-on-the-old-code)
- [Counts](#counts)
- [UI and workflow validation](#ui-and-workflow-validation)
- [Class B choices](#class-b-choices)
- [Left, and why](#left-and-why)

## Jan's decisions

| Finding | Decision (2026-12-16/17) | Built as |
|---|---|---|
| UX-09 | Nothing preselected; reverses C01 to option A | Target project empty and `required`; the server refuses a copy without one (unchanged since 2026-08-28). A copy whose target includes *Generic* asks first, naming how many projects follow it for the chosen trackers and roles. The notice: *Copied the workflow of Beta (Bug × Developer) to the generic workflow (Support × WT workflow viewer): 12 rules written.* |
| UX-20 | Rename the tab | *Project-specific workflows*; nl *Projectspecifieke workflows*, de *Projektspezifische Workflows*, es *Flujos de trabajo específicos del proyecto*, fr *Workflows spécifiques au projet*, it *Flussi di lavoro specifici del progetto*, pl *Przepływy pracy specyficzne dla projektu*, pt *Fluxos de trabalho específicos do projeto* — each derived from `label_project_workflow_rules` in its own file |
| UX-07 | Always measure | `Compatibility.state` measures every host by membership in the known-good list (a verified minor against its own entry); one red line per changed method; the sentence says CI is started by hand and the measurement is live. ADR-002 has a dated amendment; README and `docs/compatibility.md` no longer say "green before a change lands" |
| UX-10 | An all-inheriting selection is read-only | Both administration matrices show the generic rules with disabled cells and no *Save*; a cell the selected pairs disagree on is core's *(No change)*. A mixed selection, or one with *Generic* in it, is unchanged |
| UX-25 | ELK, option b | `elkjs` 0.12.2 vendored unmodified (`assets/javascripts/elk.bundled.js`, sha256 `f17e0d78…cd54c`), GPL-3.0-or-later, licence text beside it, NOTICE in the README, loaded offline on the diagram page only. Server keeps the graph, the fold rule and their specs; the browser lays out layered, right, orthogonal, a port per line end; one line with two arrowheads per two-way pair; filled boxes above the lines; fit to the page with *Full size*; the table stays and is the no-JavaScript fallback |
| core hook | Not this round | The copied core methods are unchanged |

## Every finding

Before: the audit's screenshots in `docs/audit/ux-2026-12-16/` (base `b83a4ea`;
rerun on this branch's base `6ad0998` with the same results, see *UI and workflow
validation*). After: `docs/audit/ux-fix-round1-2026-12-17/`, same file names.

| # | Sev. | Status | What changed | Before → after |
|---|---|---|---|---|
| UX-01 | minor | **fixed** | `menu_item :project_workflow_rules` on the inventory and diagnostics controllers | admin menu current: none → *Project workflows* (A10, A11) |
| UX-02 | minor | **fixed** | the area's contextual menu on both screens, without the screen itself | contextual: (none) → *Copy · Summary · … · Redmine's own workflow* (A10, A11) |
| UX-03 | minor | **fixed** | the second `html_title` dropped | `Project workflow diagnostics - Project workflows - Project workflow diagnostics - Redmine` → `Project workflow diagnostics - Project workflows - Redmine` |
| UX-04 | minor | **fixed** | `after: :workflows` | entry directly below *Workflow*, standalone and combined (A02) |
| UX-05 | minor | **fixed (documented)** | `docs/usage.md` says how to get from core's summary to the plugin's; a sixth override would change the count CLAUDE.md pins (open for Jan) | — |
| UX-06 | major | **fixed** | no `@project` on administration screens; the heading names the project | Beta's header and project menu above Administration → Administration with `Project workflows » Beta » Status transitions` (A08) |
| UX-07 | minor | **fixed** | Jan's decision, above | verified-and-silent → measured; one red line per changed method (spec-tested with a manifest the host's body is not on) (A11) |
| UX-08 | minor | **fixed** | short labels, unit after the field, one line of help, eight locales | (A18) |
| UX-09 | major | **fixed** | Jan's decision, above | *Generic* preselected, no question, *Successful update.* → nothing preselected, *Please select an item in the list.*, confirmation "…follow it there…: 3. Copy?", notice naming source, target and 12 rules (C01, C02) |
| UX-10 | major | **fixed** | Jan's decision, above | empty editable grid → generic rules, read-only, no *Save* (M05, M08) |
| UX-11 | minor | **fixed** | `project_workflow_matrix_title` | heading *Project workflows* → `Project workflows » Alpha Sub » Status transitions`; title the same in reverse (A08, M05) |
| UX-12 | minor | **fixed** | one `…` drop-down per header (core's `.drdn`) holding Yes / No / (No change) | headers wrapping mid-label → one line each at 1366 and 1024 (M03 → M03a) |
| UX-13 | major | **fixed** | the tab as an overview: grouped by tracker, one line per role, state in words, rule count as text, last change, diagram and comparison as icons; INV-3 actions in the matrix head | 30 copies of two long links → none; 15 lines in three groups (P02) |
| UX-14 | minor | **fixed** | the role's name and each state link into the matrix; no bare `0` | (P02) |
| UX-15 | minor | **fixed** | `Settings » Project-specific workflows » Bug · Developer » Status transitions` on both matrices, the comparison and the diagram; the three lead to each other | headings *Workflow* / *Workflow comparison* / *Workflow diagram* → breadcrumbs (P07, P11, P12) |
| UX-16 | minor | **fixed** | no band any more: an unreachable status is a dashed box (UX-25), so no line can cross a separator | (D02) |
| UX-17 | proposal | **built** | one sentence on both field-permissions matrices on how several roles combine | (P09) |
| UX-18 | major | **fixed** | where the status is plain text, the link carries its words and follows the status (fifth override re-anchored on the `<p>`, still five in three files) | unlabelled icon inside the label → `New ⌁ Workflow for this issue` (E12) |
| UX-19 | proposal | **left** | size M; open for Jan | — |
| UX-20 | minor | **fixed** | Jan's decision, above | *… Custom workflows · ITIL priority · Workflow* → *… · Project-specific workflows* (combined N07) |
| UX-21 | minor | **fixed** | after a save on core's *Workflow*, one line: "2 projects run their own status transitions for these trackers and roles, and are not affected by this change. *Workflow inventory*" (an `after_action`, nothing of core's overridden) | `ux21-core-save-*` |
| UX-22 | minor | **fixed** | `Tasks.backup` / `Tasks.plainly`: one line, non-zero exit | backtrace → one line |
| UX-23 | minor | **fixed** | no `external F06` in `rake -T`; the uninstall ends "Remove the plugin directory and restart Redmine." | |
| UX-24 | proposal | **partly** | the gotcha narrowed to the administration matrices; the behaviour ("Nothing changed") open for Jan | (P16 unchanged by design) |
| UX-25 | major | **fixed** | Jan's decision, above | see the next section |

Two things the walk of this round found in this round's own work, fixed before
hand-back: the copy confirmation counted a project with issue tracking off
(Gamma: 4 → 3), and the labelled link touched the status ("New⌁Workflow…").

## The diagram, measured

On the hub-shaped workflow of the walk (project Delta, tracker WT Hub, 31 moves),
in the page, by `test/walkthrough/07_diagram.mjs`:

| | before (WP9, server) | after (ELK) |
|---|---|---|
| paths | 31 | 23 (8 two-way lines) |
| arrowheads sharing a point | 22, 8 on one | 0 |
| arrows through a box they do not touch | 5 | 0 |
| two-way pairs drawn as two curves | 8 | 0 |
| width at 1366 / container | 1420 px, cut off | 1274 px in 1326 |
| at 1024 | Closed and Reopened outside the scroll box, nothing said | scaled to 982 px, "The drawing is scaled down to fit the page." and *Full size* |
| boxes | hollow, under the lines | filled, above |

The same numbers in Chromium and Firefox, at 1366 and 1024.

## Tests: what was replaced, and red on the old code

**Removed with the WP9 Ruby layout** — `spec/services/workflow_graph_layout_spec.rb`
(25 examples) and the three classes it tested. What replaces each group:

| Removed (WP9) | Replaced by |
|---|---|
| layers: chain left to right, longest path, cycle terminates, returning edge kept | `dev/check-graph-js.mjs`: one line per arrow sent, on the chain, the hub and the kinds fixture (a cycle and a two-way pair in each); ELK owns layering |
| the band: unreachable below, unmentioned in it, none when all reachable, chains and returns in it | `workflow_graph_drawing_spec.rb` "statuses a new issue cannot reach" (3), and the dashed box in the kinds fixture |
| an own empty workflow: entry node only; empty when no role | `workflow_graph_drawing_spec.rb` "an own empty workflow" (3) |
| the viewBox contains every path, every box, starts at the origin, contains the band | `check-graph-js.mjs` "the viewBox contains every box and every point of every line", per fixture |
| determinism: byte-identical twice, independent of edge order, integer path data | `check-graph-js.mjs` "the same drawing twice" and "the same drawing as the committed snapshot" (`test/graph/*.svg`); `workflow_graph_drawing_spec.rb` "determinism"; the fixtures pinned to the helper's output |
| text: wraps, truncates and says so, falls back | `workflow_graph_drawing_spec.rb` "the text in a box" (3) |
| what a routed edge carries: conditional marked; forward right-to-left; returning under | `workflow_graph_drawing_spec.rb` "the kinds of arrow"; `check-graph-js.mjs` accents and markers per kind |
| an edge spanning layers is routed through, not over, the node between | `check-graph-js.mjs` "no line passes through a box it does not touch" — the general property, on the hub |

**New readability properties** (the audit's list): no edge through a box it does not
touch; no two arrowheads within 9 px (an arrowhead's size); one path per two-way
pair, with an arrowhead at each end; the drawing fits the page (`max-width: 100%`)
or says it does not (the walk measures it at 1024); determinism.

**Red against the old layout:** `node dev/check-graph-js.mjs --geometry` on the
WP9 drawing of the same hub graph, dumped from the base code: **3 of 3 readability
checks fail** — 31 lines for 23, 7 lines through boxes (curves sampled by their
control polygon; the in-page measurement counted 5), 22 of 31 arrowheads sharing
a point. Determinism cannot fail on the old layout — WP9 was deterministic too —
and is kept for the new one.

**Server-SVG examples of the graph controller spec** (six, which read a `<svg>`
the server no longer draws) now assert the data the page hands the script (kinds,
strokes, dashes, node count, aria label); the markup half is in `check-graph-js.mjs`
(theme colour on ordinary arrows, an arrowhead per colour, no
script/style/foreignObject, escaping).

**Other specs changed with a decision, not weakened:**
`screens_spec` "preselects the generic workflow" → "selects nothing … is required"
(UX-09); "says why the grid is empty for a combination that inherits" → the same in
a mixed selection (UX-10); `projects_settings_tab_spec` four "details under a cell"
examples → five "as an overview" examples, and "offers the actions … back_url" →
"opens for a manage-only user, every combination linked" (UX-13);
`compatibility_spec` "verified … measures nothing" → "verified because it measured
its bodies" (UX-07); `permission_fields_extension_spec` selects *Generic* too (a
one-project inheriting selection has no inputs since UX-10);
`project_workflow_matrix_helper_spec` counts `aria-label` on the action links
rather than on the page (the trigger has one too, UX-12); `plugin_conventions_spec`
reads the panel-link call with its new argument (UX-18). The e2e scenarios
`copy_workflows`, `diagram` and `project_settings_tab` follow the new screens;
`admin_rules` and `core_workflow` open the row or column menu (`…`) before
clicking *No* (UX-12), and `admin_rules` finds the *New* row by the name before
the trigger, since its old pattern `New\s+Yes` no longer matches and a looser
one caught the *New issue* row. Their assertions are unchanged.

**Red on the old code**, per commit (each commit message says how): every new
example was run against the code before its commit, or the old behaviour is what
the assertion names (e.g. "selects nothing" against a page that preselected
*Generic*). The red runs that needed a separate step are the ELK `--geometry` run
above, `check-copy-js.mjs` (no script existed) and `check-bulk-js.mjs`'s nested
case (failed on `link.parentNode`).

## Counts

| | base 6ad0998 | head |
|---|---|---|
| RSpec, PostgreSQL 16 | 1389 examples, 0 failures, 2 pending | 1427 examples, 0 failures, 2 pending |
| RSpec, MySQL 8 | 1389 examples, 0 failures, 2 pending | 1427 examples, 0 failures, 2 pending |
| CI steps (release upgrade, migrate up→0→up, backfill, upgrade, uninstall, zeitwerk) | all exit 0, both databases | all exit 0, both databases |
| RuboCop via `.github/lint` | 0 offences | 0 offences (176 files) |
| `dev/check-bulk-js.mjs` | OK | OK (one check added) |
| `dev/check-copy-js.mjs` | — | 11 checks OK |
| `dev/check-graph-js.mjs` | — | 46 checks OK; `--geometry` on the old layout: 3 fail |
| e2e (`.codex/e2e.sh`, production mode) | smoke 25 pages 0 problems, core 0 problems; scenarios 140 pass, 1 fail | smoke 25 pages 0 problems, core 0 problems; scenarios 142 pass, 1 fail (the same one) |

The two pending are the redmine_itil_priority examples, which skip without that
plugin (as on the base).

## UI and workflow validation

**Installations**

| | Standalone | Combined |
|---|---|---|
| Redmine | 7.0-stable-GEOxyz `d69b485` (7.0.4.stable) | the same `d69b485` |
| This plugin | head of `fix/ux-round1` (`23098b8` for the walk; `a05da3c` combined) | `a05da3c` |
| Other plugins | none | all 44 of `harness/redmine7/kit/plugins.txt` on `redmine70-migration`, **agile, contacts, helpdesk, tags and zenedit included** (attached this time); commits in `ux-fix-round1-2026-12-17/combined-heads.tsv` |
| Database | PostgreSQL 16, own database | PostgreSQL 16, own database |
| Mode | development | development |

**Runs** (Playwright 1.5x; all exit 0, no JavaScript error, no failed request, no
horizontal page scroll — the problems logged are the confirmations the steps
accept and the 403s the refusal steps ask for):

| Walk | Standalone | Combined |
|---|---|---|
| 01 Administration | Chromium 1366; Firefox 1366 | Chromium 1366; Firefox 1366 |
| 02 Project settings (+400 inside the walk) | Chromium 1366, 1024; Firefox 1366, 1024 | Chromium 1366, 1024; Firefox 1366, 1024 |
| 03 Effect on issues | Chromium 1366, 1024; Firefox 1366, 1024 | Chromium 1366, 1024; Firefox 1366, 1024 |
| 04 Administration edits | Chromium 1366; Firefox 1366 | Chromium 1366; Firefox 1366 |
| 05 Rake tasks (a shell, no browser) | development host: transcripts `rake-01`, `-05`, `-10` | not run: the tasks are the plugin's alone, and the uninstall would take the combined host apart |
| 06 Neighbours | — (needs the other plugins) | Chromium 1366; Firefox 1366 |
| 07 Diagram (hub + chain) | Chromium 1366, 1024; Firefox 1366, 1024 | Chromium 1366, 1024; Firefox 1366, 1024 (diagram: 23 paths, 0 shared arrowheads, 0 crossings, fits; scaled with the note at 1024) |
| before, base 6ad0998 | Chromium 1366, walks 01–04, 07 | — |

Effect checks (walk 03, the authorization question — does any screen promise a rule the issue form does not apply): **20/20 in every run**, standalone Chromium and Firefox at 1366 and 1024, and combined at the same widths (with redmine_agile in the context menu and on the issue form this time).

Screenshots: `docs/audit/ux-fix-round1-2026-12-17/` — the after shots this report
cites, at Chromium 1366 (PNG, 256 colours), plus the diagram at Firefox 1024; the
walk regenerates the full set.

## Locale keys

Every new key is in all eight files (`spec/locales_spec.rb` asserts parity). Each
translation reuses the wording of the nearest key that already existed in the same
file:

| New key(s) | Patterned on (same file) |
|---|---|
| `label_project_workflow_tab` | `label_project_workflow_rules` |
| `label_project_workflow_bulk_row_menu`, `_bulk_column_menu` | `label_project_workflow_bulk_row`, `_bulk_column` |
| `notice_project_workflow_copied`, `label_project_workflow_copy_part` | `notice_project_workflow_enabled_copy`, `label_project_workflow_copy_item` |
| `label_project_workflow_copy_each_own`, `_generic_workflow`, `_of_project` | `label_project_workflow_count_own`, `_count_inherits` |
| `text_project_workflow_copy_generic_confirm`, `text_project_workflow_admin_readonly_generic` | `text_project_workflow_readonly_generic` |
| `notice_project_workflow_generic_not_reached_transitions`, `_permissions` | `label_project_workflow_count_own`, `label_project_workflow_inventory` |
| `text_project_workflow_diagnostics_verified_drifted` (and the new `_verified`) | `text_project_workflow_diagnostics_verified`, `_drifted` |
| `label_project_workflow_rule_count`, `label_project_workflow_unit_rules`, `_unit_arrows` | `text_project_workflow_bulk_changed` (*workflow rule(s)*), `text_project_workflow_graph_edge_ceiling` (*arrows*) |
| `label_project_workflow_last_change` | `label_project_workflow_diagnostics_changed` |
| `text_project_workflow_graph_legend_both`, `_scaled`, `_needs_script`, `label_project_workflow_graph_fit`, `_full_size` | `text_project_workflow_graph_legend_solid`, `_legend_dashed`, `label_project_workflow_graph_table` |
| `text_project_workflow_permissions_several_roles` | `label_project_workflow_count_own` and the permission matrix's own *read-only* / *required* words |
| settings labels and texts reworded (UX-22) | the keys they replace, same file |

## Class B choices

All in `docs/DECISIONS.md` under *Open — for Jan — 2026-12-17*: the copy
confirmation counted in the browser (A) rather than a server-side second step; the
header actions kept on single-workflow matrices; UX-05 documented rather than a
sixth override; UX-24 wording only; UX-19 not built; an unreachable status as a
dashed box rather than a group box.

## Left, and why

- **UX-19** (field rules in the panel): size M, a proposal; open for Jan.
- **UX-24** behaviour: open for Jan; the gotcha now says what happens.
- **UX-05** as an override: would change the INV-9 count in CLAUDE.md.
- **`docs/images/`** screenshots (README, usage guide) still show the old tab and
  diagram; `dev/e2e/docshots.mjs` regenerates them, not run in this round.
- **e2e `admin_tools.mjs`** asserts the host is Redmine 7.0.1; this host is 7.0.4,
  so it fails on base and head alike (pre-existing; not changed here).
