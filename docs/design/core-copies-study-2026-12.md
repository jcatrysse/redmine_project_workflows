# The plugin's copies of Redmine core: a study, December 2026

The question behind this study: the plugin copies whole core methods and swaps
one project-blind lookup in each, so every core change to one of those bodies
costs a reading, often a change, and always an alarm in the drift gate. Is there
a more stable way to hold the same behaviour?

No code is changed by this study. Numbers come from the plugin at
`redmine70-migration` `b83a4ea`, a Redmine 7.0-stable host, and a read-only
partial clone of the public `redmine/redmine` mirror (tags 5.1.0 to 7.0.4,
`7.0-stable` at `ce36f70af`, trunk at `467937a6c`).

**Short answer.** Core changes these bodies rarely: of the 27 methods the drift
gate watches, 20 have had one body from 5.1.0 (2023-10-31) to today's trunk and
7 changed once each. Most of the copies cannot be shrunk without breaking INV-4,
because core's own query *is* the defect. The three copies that matter most, on
the issue form, would disappear with a small extension point in core, and that
is the one change worth proposing upstream. Until then, the stopgap now on
`fix/core-drift-tracker` (several known-good bodies per method, each with its
origin) removes the false alarm a release and its stable branch cause between
them.

- [1. Inventory](#1-inventory)
- [2. Can each one shrink?](#2-can-each-one-shrink)
- [3. A minimal extension point in Redmine trunk](#3-a-minimal-extension-point-in-redmine-trunk)
- [4. Recommendation](#4-recommendation)

## 1. Inventory

The drift gate (`lib/redmine_project_workflows/compatibility.yml`,
`spec/upstream/core_drift_spec.rb`) watches 27 core methods. Four kinds:

- **copy** — core's body reproduced with one lookup replaced; no `super`;
- **replacement** — the plugin answers the call itself, deliberately not following core's body (the write routing of INV-1, the plugin's own admin screens);
- **delegate** — the plugin adds behaviour and calls `super`;
- **dependency** — a core method the plugin calls but does not shadow.

"Bodies" counts the distinct bodies of the core method's source text at 5.1.0,
5.1-stable, 6.0.0, 6.1.0, 7.0.0, 7.0.4, 7.0-stable and trunk; "changed in" says
where. Lines are the plugin's own method, measured with the Ruby AST.

### On the issue form (the authorization path)

| Core method | Kind | Plugin | Lines | What the plugin changes | Bodies | Changed in |
|---|---|---|---|---|---|---|
| `Issue#new_statuses_allowed_to` | copy | `patches/issue_patch.rb:101` | 43 | `IssueStatus.new_statuses_allowed(...)` (rules by tracker and roles, every project mixed) becomes `TransitionQuery.allowed_statuses(issue:, ...)`, which resolves the project's scope per (tracker, role); the status list after a tracker change uses the project's effective statuses | 1 | — (changed twice before 5.1: 4.1→4.2 and 5.0→5.1) |
| `Issue#workflow_rule_by_attribute` | copy | `patches/issue_patch.rb:13` | 37 | the inline `WorkflowPermission.where(tracker_id:, old_status_id:, role_id:)` becomes `PermissionQuery.rules_for(issue:, ...)`; the invisible-custom-field map is memoised per request | 1 | — |
| `Issue#tracker=` | copy | `patches/issue_patch.rb:75` | 16 | `tracker.issue_status_ids` (a union over every project's rules) becomes the project's effective status ids, so a tracker change keeps a status only if this project's workflow uses it | 2 | 7.0-stable after 7.0.4: `@invalid_tracker_id = nil` (git `c71c4b0ad`, #44721), also on trunk |
| `Issue#roles_for_workflow` | dependency | called by both query services | — | nothing | 1 | — |

### Project, role and tracker

| Core method | Kind | Plugin | Lines | What the plugin changes | Bodies | Changed in |
|---|---|---|---|---|---|---|
| `Project#rolled_up_statuses` | replacement | `patches/project_patch.rb:64` | 8 | the statuses of the issue filter come from each project's effective workflow per (project, tracker), not from the generic join | 2 | 5.1-stable after 5.1.0 (text only; the AST digest is the same) |
| `Project#copy` | delegate | `patches/project_patch.rb:51` | 4 | remembers whether the copy form's workflow box was ticked, then `super` | 2 | 6.0 (`send :"copy_#{name}"`, no effect on the plugin) |
| `Role#copy_workflow_rules` | replacement | `patches/role_patch.rb:13` | 3 | copies project rules and their scopes with the generic ones | 1 | — |
| `Tracker#copy_workflow_rules` | replacement | `patches/tracker_patch.rb:8` | 3 | same, for a tracker | 1 | — |

### Workflow rule classes

| Core method | Kind | Plugin | Lines | What the plugin changes | Bodies | Changed in |
|---|---|---|---|---|---|---|
| `WorkflowTransition.replace_transitions` | replacement | `patches/workflow_transition_patch.rb:6` | 8 | routes the generic save through `TransitionWriter` with `project_id` fixed at `nil` (INV-1, INV-2) | 2 | 7.0: indexed by a hash, objects instead of ids (`7b55f9e61`, `176a659b9`, #43957); nothing to follow |
| `WorkflowPermission.replace_permissions` | replacement | `patches/workflow_permission_patch.rb:18` | 8 | same, through `PermissionWriter` | 1 | — |
| `WorkflowPermission.rules_by_status_id` | replacement | `patches/workflow_permission_patch.rb:14` | 3 | the generic Fields permissions screen reads generic rows only | 1 | — |
| `WorkflowRule.copy_one` | replacement | `patches/workflow_rule_patch.rb:351` | 3 | core's copy screen copies generic rows only | 1 | — |

### Core's workflow administration screens

| Core method | Kind | Plugin | Lines | What the plugin changes | Bodies | Changed in |
|---|---|---|---|---|---|---|
| `WorkflowsController#index` | copy | `patches/workflows_controller_patch.rb:61` | 6 | the summary count gains `project_id: nil` | 1 | — |
| `WorkflowsController#edit` | copy | `patches/workflows_controller_patch.rb:69` | 12 | the matrix reads generic rows only | 1 | — |
| `WorkflowsController#find_statuses` | copy | `patches/workflows_controller_patch.rb:97` | 11 | "only statuses used by this tracker" reads generic rows only | 1 | — |

`workflows_controller_patch.rb` says why these three are rewritten rather than
corrected after `super`: "super's query *is* the defect: running it and
discarding the answer would still be a workflow query with no `project_id`
predicate."

### The plugin's own administration screens (ADR-003)

`ProjectWorkflowRulesController` is the plugin's controller, not a patch. Its
actions are modelled on core's, with the project dimension added, and the gate
watches the core bodies they were modelled on: `index` (11 lines, `:67`),
`edit` (12, `:80`), `update` (10, `:93`), `permissions` (12, `:105`),
`update_permissions` (15, `:118`), `copy` (7, `:134`), `duplicate` (16,
`:152`), `find_sources_and_targets` (10, `:201`), `find_roles` (5, `:248`),
`find_trackers` (5, `:254`), `find_statuses` (11, `:287`): 114 lines.

Core bodies: 1 each, except `permissions`, `update` and `update_permissions`,
which changed in 6.0 (2 bodies). `ProjectWorkflowMatrixHelper` holds the
plugin's own versions of `WorkflowsHelper#transition_tag` (30 lines) and
`#field_permission_tag` (27), drawing a cell that differs across a selection as
a *(No change)* select; both core bodies: 1. `#options_for_workflow_select` and
`#field_required?` are dependencies.

### In numbers

- **336 lines** of the plugin hold a copy, replacement or delegate of a core
  body: 96 on the issue form, 12 on Project, 6 on Role and Tracker, 22 on the
  rule classes, 29 in the core controller patch, 114 in the plugin's own admin
  controller, 57 in the matrix helper.
- **7 core changes in 3 years** (5.1.0 to trunk): four in 6.0.0 (Project#copy and
  three controller actions), one in 7.0.0 (`replace_transitions`), one on
  5.1-stable (text only) and one on 7.0-stable after 7.0.4 (`tracker=`). Three
  occasions raised the gate: 6.0, 7.0 and 7.0-stable. The manifest records the
  6.0 and 7.0 changes as read and followed where needed; the 7.0-stable one
  needed a line in the copy (`tracker=`, on `fix/core-drift-tracker`).
- **The alarm is the main cost**, not the churn. The 7.0-stable case alarmed on
  a body that is right for the plugin on both 7.0.4 and 7.0-stable, and with one
  digest per minor one of the two was always red. That part is what the stopgap
  addresses.

## 2. Can each one shrink?

Two techniques are available to a plugin. **Call `super` and correct
afterwards**, or **intercept only the one project-blind lookup** (usually by
giving it the project it lacks). Both have to keep INV-4: every query against
`workflows` carries a `project_id` predicate.

### `Issue#new_statuses_allowed_to` — can shrink only with hidden state, not recommended

The one lookup is a class method, `IssueStatus.new_statuses_allowed(status,
roles, tracker, author, assignee)`, which takes no project. Interception would
mean: set the issue in `RedmineProjectWorkflows::Current` around `super`, and
patch `IssueStatus.new_statuses_allowed` to resolve per project when it is set.

```ruby
def new_statuses_allowed_to(user = User.current, include_default = false)
  Current.set(workflow_issue: self) { super }
end
# and on IssueStatus's singleton class:
def new_statuses_allowed(status, roles, tracker, author = false, assignee = false)
  issue = Current.workflow_issue
  return super unless issue   # every other caller: core's project-blind query
  TransitionQuery.allowed_statuses(issue: issue, ...)
end
```

- **Size:** M (the tracker-change branch, `tracker.issue_status_ids`, still needs its own interception).
- **Risk:** hidden state. A nested call for another issue reads the wrong one unless the setter nests, and every caller that does not set it runs core's query. That fallback is a workflow query with no `project_id`, which is INV-4's defect again.
- **Invariants:** INV-4 (the fallback), INV-7 (a context that leaks between issues widens what a user may do).

Shrinks 43 lines to about 15, spread over two places that have to agree.
**Not recommended**: the copy is longer, but it can be read in one place.

### `Issue#workflow_rule_by_attribute` — cannot shrink

The lookup is inline: `WorkflowPermission.where(tracker_id:, old_status_id:,
role_id:)`. There is no method to intercept short of patching
`WorkflowPermission.where`, which nobody should. Calling `super` and correcting
afterwards does not work either. The rules of every project are already merged
per field and role inside the method, and the generic rule a project has
replaced cannot be told apart in the answer. **It stays a copy until core
offers a seam** (section 3).

### `Issue#tracker=` — can shrink with `super`, but only with an INV-4 exception

Core keeps the status when `tracker.issue_status_ids` includes it. That list is
the union over every project, so a superset of any one project's. So `super`
followed by narrowing is exact:

```ruby
def tracker=(tracker)
  super
  if status && tracker && !effective_status_ids_for(tracker).include?(status.id)
    self.status = default_status
  end
  self.tracker
end
```

- **Size:** S. It removes the copy and its whole drift exposure; the `@invalid_tracker_id` line would have come along by itself.
- **Risk:** core's project-blind `Tracker#issue_status_ids` still runs on every tracker change. The narrowing has to reproduce core's "the status was the default of the old tracker" branch exactly.
- **Invariants:** INV-4, read strictly as this plugin does (`workflows_controller_patch.rb`), forbids running a project-blind workflow query even when its answer is corrected.

Worth doing **only if Jan accepts a named exception** to INV-4 for a query whose
answer can only be wider than the right one. Otherwise it stays a copy.

### `Project#rolled_up_statuses` — cannot shrink

Core's body is one generic join over `workflows`; the plugin's needs
(project, tracker) pairs. Nothing to call or intercept.

### The four replacements on the rule classes, and `Role`/`Tracker#copy_workflow_rules` — already minimal

Each is three to eight lines delegating to a writer or a query service. They do
not follow core's body by design: INV-1's write isolation is routed through
them. Nothing to shrink. Their digests are watched so that a change in core's
*contract* (payload shape, callers) is read, not so that a body is followed.

### `Project#copy` — already a delegate

Four lines and `super`.

### `WorkflowsController#index`, `#edit`, `#find_statuses` — cannot shrink, and say why

The comment in `workflows_controller_patch.rb` is right: core's query is the
defect, and running it to discard its answer would still be a workflow query
with no `project_id` predicate. Core has no `project_id` column, so core cannot
be asked for the predicate either. 29 lines; one body each since 5.1.0.

### `ProjectWorkflowRulesController` — could inherit, would trade one risk for another

The plugin's controller could subclass `WorkflowsController` and override only
the finders and the writes. That is about 60 lines less, size M. But then a
change in a core action flows into the plugin's own screens without anybody
reading it: the opposite of what the gate is for, and on screens that write to
every project at once. **Not recommended.** These screens are the plugin's own
(ADR-003); their bodies changed once in three years (6.0).

### The matrix helper — keep

The two cells are drawn differently on purpose (*(No change)* as a select).
Calling core's helper and editing its HTML would be more fragile than the copy.

## 3. A minimal extension point in Redmine trunk

### What core would add

One overridable method on `Issue` that answers "which workflow rules apply to
this issue", used where core today queries `workflows` for one issue:

```ruby
# app/models/issue.rb

# Returns the workflow rules that apply to this issue. Plugins can override it
# to restrict the rules, for example to those of the issue's project.
def applicable_workflow_rules
  WorkflowRule.all
end
```

Its three use sites, each a one- or two-line change:

1. `#workflow_rule_by_attribute`: `WorkflowPermission.where(...)` becomes
   `WorkflowPermission.where(...).merge(applicable_workflow_rules)`.
2. `#new_statuses_allowed_to`: `IssueStatus.new_statuses_allowed` gains an
   optional last argument `rules = WorkflowRule.all`, merged into its
   `workflows` join; the issue passes `applicable_workflow_rules`.
3. `#tracker=` and the tracker-change branch of `#new_statuses_allowed_to`:
   `tracker.issue_status_ids` becomes a list read through the same relation
   (for example `Tracker#issue_status_ids(rules = WorkflowRule.all)`).

**Size in core:** about 20 changed lines in `issue.rb`, `issue_status.rb` and
`tracker.rb`, plus unit tests (a subclass or a stub overriding the method and
asserting that each of the three answers follows it): about 60 lines of tests.
Behaviour without an override: identical, since `WorkflowRule.all` adds no
condition.

### What the plugin would lose

The three issue-form copies, 96 lines: `Issue#new_statuses_allowed_to`,
`#workflow_rule_by_attribute` and `#tracker=`. They are replaced by one override
of about ten lines returning the resolved relation, which is what
`Services::Resolver` already computes: per (tracker, role), the project's rows
where a scope exists, else the generic rows. Every row carries its `project_id`
predicate (INV-4 holds, inside one relation). These are the copies on the
authorization path and the only ones whose core bodies changed semantically in
the plugin's lifetime (4.2, 5.1, 7.0-stable). A second hook on `Project` for
`rolled_up_statuses` would remove 8 more lines; it is optional. The
administration copies stay: core has no project dimension there to hook into.

### How the plugin detects the hook

Not with `respond_to?`. CLAUDE.md forbids it as a version test: finding F02 had
two neighbouring plugins answer `true` for a core helper that core did not
have. The hook counts as core's when the method is defined on `Issue` itself
*in core's own file*:

```ruby
def self.core_workflow_rules_hook?
  method = Issue.instance_method(:applicable_workflow_rules)
  method.owner == Issue && method.source_location&.first == Rails.root.join('app/models/issue.rb').to_s
rescue NameError
  false
end
```

With the hook, `IssuePatch` prepends only the override. Without it, the three
copies are prepended as today, and the drift gate keeps watching them on those
hosts. Both paths need the issue-form specs to run, so the CI matrix gains one
cell (a Redmine with the hook) for as long as both exist.

### Existing redmine.org issues

Checked on 2026-12-17; every link was opened.

- [Feature #973 "Assign different status sets and workflows for separate projects"](https://www.redmine.org/issues/973): open since 2008-04-02, status New, last updated 2026-01-27. It has a comment by this plugin's author pointing to the plugin and offering a patch; no reply from the core team is shown.
- [Feature #35544 "Define Workflow per Project"](https://www.redmine.org/issues/35544): Closed (2021). A contributor closed it saying the tracker defines the workflow and a different workflow needs another tracker. It has a comment pointing to this plugin (2026-01-27).
- [Feature #10039 "Issue statuses for each project"](https://www.redmine.org/issues/10039): closed by a core developer in 2016 as a duplicate of #973.
- [Feature #1853 "Make Projects truly independent of each other"](https://www.redmine.org/issues/1853), [Feature #559 "Workflow Enhancements"](https://www.redmine.org/issues/559), [Feature #3450 "Project WorkFlow"](https://www.redmine.org/issues/3450), [Feature #4828 "Dynamic / modular workflows"](https://www.redmine.org/issues/4828): open, status New, user comments only.

None of them carries a statement from the core team that per-project workflows
would be accepted or refused.

### Chance of acceptance, honestly

Low for the feature, somewhat better for the hook. In eighteen years #973 has
received no answer from the core team, and the one closure on record (#35544)
says the tracker *is* the workflow. A hook is a different request. It changes
no behaviour, it is about twenty lines with tests, and it states a plugin use
case without asking core to adopt the feature. But core rarely adds extension
points without a core use of its own. **A fair estimate is one in four.**

The patch is worth writing anyway, for two reasons:
- **Its own merit:** a trunk patch that needs nothing else, on #973 or a new
  issue linked to it, showing the plugin as the user.
- **A local fallback:** carried in GEOxyz it is about twenty lines, which is
  cheaper than the copies.

### The consequence for GEOxyz

Until a release carries the hook, it would be a private commit on
`7.0-stable-GEOxyz`. A new extension point is a feature, not a fix, so the
earliest release is **7.1**, and only if accepted before 7.1's freeze.

Meanwhile:
- **Upgrades:** every merge of upstream `7.0-stable` into the GEOxyz branch can
  conflict in `issue.rb`'s three bodies, exactly where the plugin's copies
  conflict today. The cost moves from the plugin to the branch, it does not
  vanish.
- **Both paths stay alive:** the plugin keeps both paths, because other
  installations run stock Redmine.

## 4. Recommendation

In this order:

1. **Keep the stopgap** (size S, done: `fix/core-drift-tracker`). Several
   known-good bodies per method, each with its origin, end the false alarm
   between a release and its stable branch. Rule unchanged: read the diff,
   follow it in the copy with a test, only then add the digest.
2. **Write the core patch for the hook** (core S, about 20 lines plus 60 of
   tests; plugin M: the override, the detection, the dual path, one CI cell).
   Submit it to trunk on #973 or a new issue. It is the only change that removes
   the copies on the authorization path, the ones whose core bodies have actually
   changed meaning.
3. **Decide whether GEOxyz carries the hook** before upstream accepts it (Jan's
   call). Yes: the plugin uses it there from the next deploy, and the branch
   carries about 20 lines of `issue.rb`. No: the copies stay until 7.1 or
   later.
4. **Leave the other copies as they are.** The replacements are minimal by
   design; the core-controller and admin-screen copies cannot call `super`
   without breaching INV-4 and changed once in three years. Inheriting from core's
   controller (section 2) would trade a reading for a silent change.
5. **Not recommended:** intercepting `IssueStatus.new_statuses_allowed` through
   request-scoped context (hidden state, an INV-4 fallback). `tracker=` through
   `super` only with an explicit INV-4 exception from Jan; on its own it saves
   16 lines.
