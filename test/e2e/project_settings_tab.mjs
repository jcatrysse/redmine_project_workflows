// Project settings -> Project-specific workflows: the tab, and the three state actions behind it
// (give own workflow as a copy, give own empty workflow, return to the generic
// one, and empty an own workflow). As manager (manage permission), viewer
// (view only), reporter (neither), outsider (no membership) and admin.
import { e2e } from '../../.codex/e2e/lib.mjs';
import { reset, scopes, ruleCount, acceptDialogs, assert, forge } from './support.mjs';

const ids = reset();
const P = ids.project, BUG = ids.trackers.Bug, FULL = ids.roles['E2E full'];
const tab = '/projects/e2e-project/settings?tab=project_workflows';
const t = await e2e('project_settings_tab');

// --- manager: every action ---------------------------------------------------
// Since UX-13 (walk of 2026-12-16) the tab is an overview grouped by tracker,
// and the three actions of INV-3 are in the head of the matrix each line opens.
await t.login('manager');
let dialogs = acceptDialogs(t.page);
await t.go(tab);
const table = t.page.locator('table.project-workflow-settings');
assert(t, await table.count() === 1, 'manager sees the Project-specific workflows tab with its table');
const rows = await table.locator('tbody tr.project-workflow-row').count();
assert(t, rows === 9, `one line per enabled tracker x role held in the project (3 x 3), got ${rows}`);
assert(t, (await table.locator('td', { hasText: 'Follows the generic workflow' }).count()) === rows * 2,
  'every combination, both kinds of rule, starts as "Follows the generic workflow"');
assert(t, await t.page.getByText('Give own workflow (copy of the generic one)').count() === 0,
  'the tab itself offers no action: they are in the matrix head');
await t.shot('manager-inherits', 'Manager: the tab, every combination follows the generic workflow');

const bugFull = table.locator('xpath=.//tr[contains(@class,"project-workflow-row")][td[contains(@class,"name")]//a[normalize-space()="E2E full"]][preceding-sibling::tr[contains(@class,"group")][1]//span[contains(@class,"name")][normalize-space()="Bug"]]').first();
const transitionsCell = bugFull.locator('td.project-workflow-transitions');
const permCell = bugFull.locator('td.project-workflow-permissions');
// Opens the matrix from the line's state link, takes the action in its head,
// and comes back to the tab the way a person does: Settings in the contextual menu.
async function act(cell, text) {
  await t.go(tab);
  await Promise.all([t.page.waitForURL(/workflow\/(transitions|permissions)/), cell.locator('a').first().click()]);
  await t.settle();
  await Promise.all([t.page.waitForLoadState('load'),
                     t.page.locator('.project-workflow-scope a', { hasText: text }).first().click()]);
  await t.settle();
  await Promise.all([t.page.waitForURL(/settings/), t.page.locator('#content .contextual a', { hasText: 'Settings' }).first().click()]);
  await t.settle();
}

await act(transitionsCell, 'Give own workflow (copy of the generic one)');
t.check('give own workflow (copy)');
assert(t, dialogs.length === 1, 'the browser asked for confirmation before taking the workflow over');
const generic = ruleCount({ tracker: BUG, role: FULL });
const own = ruleCount({ project: P, tracker: BUG, role: FULL });
assert(t, own === generic && own > 0, `the project got a copy of the generic rules (${own} of ${generic})`);
assert(t, (await transitionsCell.textContent()).includes('Own workflow'), 'the line now says "Own workflow"');
assert(t, (await transitionsCell.textContent()).includes(`${own} rule`), 'with the rule count as text');
await t.shot('manager-own-copy', 'Manager: Bug x E2E full transitions taken over as a copy');

// Empty it: the scope stays, the rules go (INV-3, third state).
dialogs.length = 0;
await act(transitionsCell, 'Empty this workflow');
t.check('empty own workflow');
assert(t, ruleCount({ project: P, tracker: BUG, role: FULL }) === 0, 'emptying deletes the project rules');
assert(t, scopes(P).length === 1, 'and keeps the decision (scope) in place');
assert(t, /Own empty workflow/i.test(await transitionsCell.textContent()), 'the line says "Own empty workflow"');
await t.shot('manager-own-empty', 'Manager: after Empty the combination is an own EMPTY workflow, distinct from inheriting');

// Return to the generic workflow: scope and rules gone.
await act(transitionsCell, 'Return to the generic workflow');
t.check('return to generic');
assert(t, scopes(P).length === 0, 'returning removes the decision');
assert(t, (await transitionsCell.textContent()).includes('Follows the generic workflow'), 'the line follows the generic workflow again');

// Own empty workflow straight away, on field permissions.
await act(permCell, 'Give own empty workflow');
assert(t, JSON.stringify(scopes(P)) === JSON.stringify([[BUG, FULL, 'permissions']]), 'give own empty workflow creates one permissions scope and no rules');
await t.shot('manager-perm-empty', 'Manager: field permissions given an own empty workflow directly');

// A forged request for a tracker that does not exist is refused, nothing written.
const forged = await forge(t, 'POST', `/projects/e2e-project/workflow/scope?tracker_id=999999&role_id=${FULL}&rule_type=transitions&source=copy`);
assert(t, forged === 404, `a scope request naming a tracker that does not exist answers 404 (got ${forged})`);
assert(t, scopes(P).length === 1, 'and writes nothing');

// --- viewer: reads, cannot change --------------------------------------------
await t.login('viewer');
await t.go(tab);
assert(t, await t.page.locator('table.project-workflow-settings').count() === 1, 'viewer sees the tab');
assert(t, await t.page.getByText('Give own workflow (copy of the generic one)').count() === 0, 'but is offered no action');
await t.shot('viewer-readonly', 'Viewer (view permission only): the tab is shown read-only, no actions');
const viewerPost = await forge(t, 'POST', `/projects/e2e-project/workflow/scope?tracker_id=${BUG}&role_id=${FULL}&rule_type=transitions&source=copy`);
assert(t, viewerPost === 403, `a viewer posting the enable action directly gets 403 (got ${viewerPost})`);
assert(t, scopes(P).length === 1, 'and nothing is written');

// --- reporter: no plugin permission, no tab -----------------------------------
await t.login('reporter');
await t.go('/projects/e2e-project/settings', { status: 403 });
await t.shot('reporter-no-settings', 'Reporter (no plugin permission, no project settings): project settings refused');
await t.go(`/projects/e2e-project/workflow/transitions?tracker_id=${BUG}&role_id=${FULL}`, { status: 403 });
await t.shot('reporter-matrix-403', 'Reporter: the project matrix URL answers 403');

// --- outsider: the private project stays invisible ---------------------------
await t.login('outsider');
await t.go(`/projects/e2e-private/settings?tab=project_workflows`, { status: 403 });
await t.go(`/projects/e2e-private/workflow/transitions?tracker_id=${BUG}&role_id=${FULL}`, { status: 403 });
await t.shot('outsider-private-403', 'Outsider: the private project and its workflow are refused');

// --- admin: sees the tab on every project ------------------------------------
await t.login('admin');
await t.go('/projects/e2e-private/settings?tab=project_workflows');
assert(t, await t.page.locator('table.project-workflow-settings').count() === 1, 'admin sees the tab on the private project');
await t.shot('admin-private-tab', 'Admin: the Workflow tab of the private project');

await t.done();
