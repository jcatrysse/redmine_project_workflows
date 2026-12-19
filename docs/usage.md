# Using it

The plugin adds two things: an administration area for editing many projects'
workflows at once, and a **Project-specific workflows** tab in project settings so a project can
manage its own without an administrator.

- [The three states](#the-three-states)
- [Project settings → Project-specific workflows](#project-settings--project-specific-workflows)
- [Administration → Project workflows](#administration--project-workflows)
- [Editing several workflows at once](#editing-several-workflows-at-once)
- [Filling a matrix in fewer clicks](#filling-a-matrix-in-fewer-clicks)
- [Comparing with the generic workflow](#comparing-with-the-generic-workflow)
- [The workflow diagram](#the-workflow-diagram)
- [On the issue form](#on-the-issue-form)
- [Copying a workflow to other projects](#copying-a-workflow-to-other-projects)

## The three states

For each combination of project, tracker and role, exactly one of these is true:

| State | What it means |
|---|---|
| **Follows the generic workflow** | Nothing is stored for this project. It uses the workflow every project shares. |
| **Own workflow** | The project has its own rules, and only those apply. |
| **Own empty workflow** | The project has its own workflow and it is empty, so nothing is permitted. |

Two rules follow from this and are worth learning before anything else.

**An own workflow replaces the generic one.** It is never added to it. Once a
project has taken a combination over, the generic rules for that combination do
not apply at all, including for the transitions the project did not mention.

**Nothing is inherited between projects.** A subproject does not get its parent's
workflow. It either has its own or follows the generic one.

Because a project workflow replaces rather than extends, *Give own workflow*
starts from a copy of the generic one. The empty variant is a separate action,
and it is deliberate: an own empty transitions workflow means no issue in that
project can change status for that role.

Redmine's own **Administration → Workflow** links to the plugin's screens from
its edit and field-permissions pages (*Project workflows*, in the contextual
menu). Its **Summary** page does not: Redmine renders no contextual menu there,
and the plugin adds nothing to a screen without a place to hang it on that it can
test (UX-05 of the 2026-12-16 walk). From that summary, use **Administration →
Project workflows**, directly below *Workflow* in the menu; its own summary
counts per project.

## Project settings → Project-specific workflows

Anyone with one of the plugin's two permissions gets this tab. It opens the way
Redmine's own **Administration → Workflow** does: the *Status transitions* and
*Fields permissions* tabs, a **Role** and a **Tracker** of this project, **Edit**,
and *Only display statuses that are used by this tracker*. **Edit** opens the
matrix of the tab you are on. The roles are those somebody holds in the project. **Edit** opens the
matrix for that role and tracker; the same selection sits above the matrix, so
another combination is one choice away, and the address keeps the selection for
reload, back and bookmarks.

![The Project-specific workflows tab: Role, Tracker and Edit](images/project-workflow-tab.png)

Above the matrix is the state of the combination, own workflow or following the
generic one, with the actions to take it over, empty it and give it back.

**Summary**, top right on the tab and on the matrix, is the overview: grouped by
tracker the project has enabled, one line per role. Each line shows, for status
transitions and for field permissions, the state in words and, for a workflow of
the project's own, how many rules it holds; then who changed it last, and at the
end the diagram and the comparison as icons. Click the role, or a state, to open
that matrix with the selection filled in.

Three things to know:

- **One combination at a time.** The project matrix edits one tracker and one
  role. The administration screens are where you edit many at once.
- **A combination the project has not taken over is read-only** and shows the
  generic workflow, so you can see what you would be copying.
- **The built-in roles are not offered here.** *Non member* and *Anonymous* have
  no members in any project. An administrator can still give a project its own
  workflow for them from the administration area; if one has, the role does
  appear, in the selection and in the summary, so the project can see it and
  hand it back.

### The two permissions

Under *Issue tracking* in **Administration → Roles**:

| Permission | What it allows |
|---|---|
| **View the project's workflow** | Read the tab, its summary, the matrices, the comparison and the diagram. |
| **Manage the project's workflow** | Take a workflow over, edit it, empty it, and return it to the generic one — for that project only. |

Editing a project's own matrix looks like Redmine's own workflow grid, with a
panel above it saying which state you are in:

![A project's own transitions matrix](images/project-matrix.png)

## Administration → Project workflows

This is the plugin's own screen. Redmine's **Administration → Workflow** is
unchanged and still edits the workflow every project shares; it carries a link
across to this one.

It opens on the edit screen, as Redmine's own *Workflow* does: **Project**,
**Role** and **Tracker**, **Edit**, then the matrix, with the tabs *Status
transitions* and *Fields permissions*. Nothing is drawn until you press
**Edit**; the selection starts on the generic workflow and on the first role and
tracker, as Redmine's does, and is kept in the address.

Top right are **Copy**, **Summary** (the tracker × role count grid, per project
selection; a count opens the matrix with that selection), the **Workflow
inventory**, **Diagnostics**, and a link to Redmine's own workflow screen.

When the selection names one tracker and exactly one workflow, **Workflow
diagram** comes first among them: for the generic workflow it draws that
workflow on a page of this screen, for a project it opens the project's own
diagram. For a project with its own workflow and one role, **Compare with the
generic workflow** follows it. A selection of several workflows, trackers, or the
generic workflow beside a project offers neither: drawing them one under the
other was measured too slow to be useful (`docs/DECISIONS.md`, 2026-12-18).

A project's own screens know only its trackers and the roles it uses (a member
holds the role, or the project has its own workflow for it), so the links name
only those. Select *all* roles and the diagram is drawn for the roles the
project uses, and a line under the selection names the ones it leaves out. If
none of the selected roles is used there, or the tracker is not enabled in that
project, there is no link and that line says why.

The inventory answers the question the summary grid cannot — which projects have
taken a workflow over:

![The workflow inventory](images/inventory.png)

It shows only the projects that decided something unless you ask for everything.

> Earlier alpha releases put the project controls on Redmine's own workflow
> screens. If you have a bookmark to one of those with a project in its address,
> the project part is now ignored. Use **Administration → Project workflows**.

## Editing several workflows at once

The administration matrices take a selection: several trackers, several roles
and several projects, with **Generic** as one more entry in that list.

![The administration transitions matrix over a selection](images/admin-matrix.png)

Archived projects are not offered, and *(All)* means every project that is not
archived. A workflow written for an archived project governs nothing, since
nobody but an administrator can reach it. If an archived project already has one,
the inventory still reports it and its link still opens the matrix.

What the selection means when you save:

- **Cells you leave alone stay alone.** A cell whose value differs across the
  selection carries a *(No change)* option, and saving with it selected leaves
  each of those workflows as it was. On the transitions matrix such a cell
  becomes a dropdown where an agreeing cell is a checkbox, so you can see which
  cells disagree at a glance.
- **Cells you change are written to all of them.** One click with three trackers,
  two roles and ten projects selected writes sixty workflows. A sentence above
  the matrix gives that number for your selection.
- **Saving does not give a project a workflow of its own.** Only the three state
  actions do that. A combination that still follows the generic workflow shows an
  empty matrix, and Save leaves it alone rather than writing that emptiness back.
  A message after the save says how many it left alone.
- **The state actions act only where they mean something.** *Give own workflow*
  touches only combinations that currently follow the generic one, so pressing it
  twice does not discard the first result.
- **Generic is not a project.** It can be edited as one more member of the
  selection, but it cannot be given its own workflow, emptied or handed back — it
  *is* what the others fall back to.

## Filling a matrix in fewer clicks

Every row and column of a transition matrix carries **Yes**, **No** and
**(No change)** next to its name, which set that whole row or column at once.

Redmine's own check-all toggle still works as before. What it never reached is a
cell whose value differs across the selection: that renders as a dropdown rather
than a checkbox, and a toggle that selects checkboxes skips exactly the cells
with the manual work in them. These three actions reach both kinds.

**(No change)** appears only when the selection covers more than one workflow. It
puts each cell back to the value the page was opened with.

Nothing is written until you press **Save**. Once you have used a row or column
action, a line above the matrix says how many cells changed, how many workflow
rules that stands for, and offers **Undo**. Undo steps back one action at a time
and restores the value each cell held before that action.

## Comparing with the generic workflow

From the tab's *Summary*, from either project matrix, from the inventory, and
from *Administration → Project workflows* when one project is selected,
**Compare with the generic workflow** shows exactly which rules differ for one
tracker, one role and one kind of rule.

![The comparison screen](images/compare.png)

The page is the edit screen's matrix, read-only, with every cell marked by the
side its rule is on, and a legend above it:

- **Status transitions:** a green ✓ is a move only this project allows, a red,
  struck-through ✓ one only the generic workflow allows, a grey ✓ one both allow;
  an empty cell is a move neither allows. The author and assignee grids are there
  too, folded when neither side has a rule in them.
- **Field permissions:** each cell shows this project's value. Where the generic
  workflow says something else, its value is shown struck through beside it, so
  the difference is readable without hovering.

Hovering a cell names its state as well. Below the matrix, *Differences as a
list* unfolds the same differences as lines, each saying which side it is on.
There is no "wins" column, because there is no contest — an own workflow replaces
the generic one entirely.

A combination the project has not taken over says there is nothing to compare.
One whose rules happen to match the generic ones says so rather than drawing a
matrix with nothing marked.

Beside the state, **Updated by … ago** says who last changed those rules. The
date the decision was taken is kept separately from the date the rules last
changed, so re-saving a matrix does not look like a fresh decision.

## The workflow diagram

**Workflow diagram**, from the tab's *Summary*, the top of both matrices and the
issue-form panel, draws a project's status transitions for one tracker. The
generic workflow's diagram is on *Administration → Project workflows*, for an
administrator.

![The workflow diagram](images/workflow-diagram.png)

Redmine decides its workflow per tracker *and per role*, so the diagram has a
**Roles shown** selector and starts on the roles you hold in that project.
Picking *Developer* answers "what may a developer actually do here".

Under the drawing, in words:

- **Cannot be reached from a new issue** — a status no sequence of permitted
  moves leads to. Drawn below a dotted line rather than in the flow.
- **Nothing leads out of these** — a status an issue can enter and never leave.
  Sometimes a deliberate terminal *Closed*; sometimes a rule somebody forgot.
- **Not used by the selected roles** — a status the tracker's workflow uses under
  some other role.

Three kinds of arrow, and a legend that names the ones actually on the page,
each with a sample of the line it describes:

| | |
|---|---|
| **Solid**, in the page's own colour | A change anyone holding the role may make. |
| **Dashed**, blue | A change only the author or the assignee may make. |
| **Dotted**, amber | Redmine's own fallback rather than a rule — see below. |

A status in a dashed box below the dotted line cannot be reached from a new
issue.

**Colour is the second signal, never the only one.** The line style is what
distinguishes the three kinds, and the legend says each of them in words, so the
picture reads the same in greyscale or to somebody who cannot separate the hues.
Ordinary arrows and every box keep the page's own colour, so a Redmine theme
still owns most of the drawing; the two accents are fixed, because a plugin that
ships no stylesheet cannot read the theme to derive one. Both were measured to
stay legible on a white page, on Redmine's alternate row grey and on two common
dark-theme backgrounds.

Underneath is the same workflow as a table, which is what a screen reader reads,
what Ctrl-F finds and what prints legibly.

Two details:

- **The dotted arrow.** A stock Redmine has no rule in the *New issue* row, and
  creates issues anyway: with no rule, a new issue starts on the tracker's
  default status. The diagram draws that as a dotted arrow so those statuses are
  correctly reported as reachable. Add a *New issue* rule and it disappears.
- **A workflow that permits nearly everything is not drawn by default.** Redmine's
  default workflow lets every status become every other one, and a line between
  every pair of boxes answers nothing. The page says so and folds the picture
  away behind *Show the diagram anyway*. The table and the lists stay.

The diagram is behind the **View the project's workflow** permission, because it
shows what other roles may do. It draws transitions only: field permissions are a
property of a status rather than of a move, so the comparison screen is where
those are read side by side.

## On the issue form

Two things sit next to the status list when you create or edit an issue.

**Redmine's own help icon** lists every status you may pick with the description
an administrator wrote for it. That is core's, and the plugin makes it correct:
the list is your project's effective workflow, never another project's. It stays
invisible until somebody fills those descriptions in at **Administration → Issue
statuses**, which is worth doing once.

**Workflow for this issue** is the plugin's, and answers what the status list
cannot:

![The workflow panel on the issue form](images/issue-workflow-panel.png)

- **Which workflow applies**, in the same three words used everywhere else, with
  one line per role you hold.
- **Status changes allowed from here**, with what each requires — anyone with the
  role, only the author, only the assignee — and whether the status list is
  offering it right now.
- **Statuses that lead to this one**, so "how did this issue get here" is
  answerable.

The panel says what the workflow allows. The status list stays the authority for
what you may do this minute, and every difference between the two carries its
reason: Redmine withholds a closed status from an issue with an open subtask, for
instance, and the panel shows Redmine's own sentence for it.

The case it exists for: a project with an **own empty workflow** permits nothing,
and Redmine's response is not an empty dropdown but *no status control at all*,
with nothing to say why. Redmine does the same without this plugin for any status
with nothing leading out of it. So the link is there whenever the status list is
not, which is where it is needed most.

It costs nothing until you open it — the form gets a link, and the panel loads
when you click it. It is on the single-issue forms only, not on bulk edit, where
a selection can span projects and trackers.

## Copying a workflow to other projects

**Administration → Project workflows → Copy** applies one workflow to several
projects at once: pick a source tracker, role and project (or the generic
workflow), then the targets.

Copying a project in Redmine also copies its workflow. *Copy project* offers
**Project workflows (N)** among *Members*, *Issues* and the rest, ticked like all
of them; the number counts what would come across. Untick it and the copy starts
from the generic workflow. A copy into a project that already runs its own
workflow leaves that project's decisions alone.
