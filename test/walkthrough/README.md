# UX walkthrough

The walk behind `docs/audit/ux-walkthrough-2026-12-16.md`: the plugin used as a
person uses it, starting from My page or Administration and moving through the
visible controls, in Chromium and Firefox, at several widths, as every role that
meets the plugin. It complements `test/e2e/` (one scenario per function, pages
reached by URL); it does not replace it.

**Development databases only.** `seed.rb` resets the password of `admin` and of
every `wt-*` user to a value published here, and refuses to run unless
`RAILS_ENV` is `development`.

These are Playwright scripts, not specs: `rspec` never loads them (it reads
`spec/**/*_spec.rb` only), and nothing in CI runs them.

| File | What it walks |
|---|---|
| `seed.rb` | Synthetic users, roles, five projects (one a subproject, one without issue tracking, one with a hub-shaped workflow on a tracker of its own), custom fields, issues; resets the walkthrough projects on every run |
| `01_admin.mjs` | Administration: finding the area, its screens, getting back, plugin settings, the two permissions on the role form |
| `02_project.mjs` | Project settings, Workflow tab: as manager (take over, edit, compare, diagram, empty, return), as viewer, refused for the others, in Dutch, at 1024 and 400 px |
| `03_effect.mjs` | The issue form, the panel, the context menu and bulk edit, a tracker change and a role change, checked against what the screens promise; writes `effect-checks-*.json` |
| `04_admin_edits.mjs` | The copy screen with its default target, a matrix over several projects with the row actions and Undo, the state actions there |
| `05_rake.sh` | The rake tasks, transcripts to `rake-*.txt`. **Destructive**: runs uninstall and migrates back up |
| `06_neighbours.mjs` | Combined installation only: redmine_itil_priority's Impact and Urgency, redmine_custom_workflows' settings tab |
| `07_diagram.mjs` | The workflow diagram on a hub-shaped workflow (project Delta, tracker WT Hub): reached by the visible controls, then measured (shared arrowheads, arrows through boxes, two-way pairs, empty area); saves the SVG |
| `08_edit_first.mjs` | Both areas starting on the edit screen, as core's Administration → Workflow does: the administrator's landing next to core's, the selection kept in the address, the Summary links into the edit screen and back; the project tab as manager, viewer and refused, in Dutch. Needs a fresh seed, so it is not in `run.sh`'s default list: `run.sh 08_edit_first`. `WT_PHASE=before` records only the landings, for a before/after pair |
| `summary.mjs` | Reads every log and prints what differs between runs |
| `run.sh` | Seeds, then runs the walks in order |

## Running it

On a Redmine with this plugin, default data loaded (`rake redmine:load_default_data`)
and a server running. **Not against production**: the seed resets its own
projects, and walk 4 and 5 write to the database.

```
export REDMINE_DIR=/path/to/redmine WT_URL=http://127.0.0.1:3000
WT_INSTALL=standalone WT_BROWSER=chromium WT_WIDTH=1366 test/walkthrough/run.sh
WT_INSTALL=standalone WT_BROWSER=firefox  WT_WIDTH=1366 test/walkthrough/run.sh 01_admin 02_project 03_effect
WT_INSTALL=standalone WT_BROWSER=chromium WT_WIDTH=1024 test/walkthrough/run.sh 02_project 03_effect
REDMINE_DIR=... test/walkthrough/05_rake.sh      # separately, on a throwaway database
node test/walkthrough/summary.mjs
```

`run.sh` seeds before the walks; `03_effect` expects the workflow `02_project`
made through the screens, so run them in that order. `03_effect` ends by moving
`wt-dev` to another role in Beta, so run `06_neighbours` on a fresh seed:
`test/walkthrough/run.sh 06_neighbours`. Every user's password is
`WT_PASSWORD` (default `Walkthrough1!`), the admin's included: the seed sets it.

Output goes to `WT_OUT` (default `docs/audit/ux-2026-12-16/`): one screenshot per
step, named `<install>-<walk>-<step>-<browser>-<width>`, PNG for Chromium at
1366 and JPEG for the other runs, and one JSON log per run with, for every step,
the browser title, the page heading, the menu item marked current, the flash,
whether the page scrolls sideways and any browser error. Only a selection of the
screenshots of 2026-12-16 is committed (the ones the report cites, and an entry,
key-step and result shot per walk and installation); a rerun writes the full
set, so commit a selection again rather than all of it.

Needs Node and Playwright with Chromium and Firefox. The scripts find Playwright
in the working directory or a global install.
