// Walk 4: an administrator changes workflows from the plugin's administration
// area: the copy screen with its default target, a matrix over several projects
// with the row and column actions and Undo, and the state actions there.
// Writes to the generic workflow of "WT workflow viewer" only, which seed.rb
// resets on the next run.
import { walk } from './lib.mjs';

const t = await walk('admin-edits');
const p = () => t.page;

async function toArea() {
  await t.clickLink('Administration', '#top-menu');
  await t.clickLink('Project workflows', '#admin-menu');
}
async function coreSummaryCount(tracker, role) {
  await t.clickLink('Workflow', '#admin-menu');
  await t.clickLink('Summary', '#content .contextual');
  const roles = (await p().locator('table.list thead th').allInnerTexts()).map(s => s.trim());
  const col = roles.indexOf(role);
  const row = p().locator('table.list tbody tr', { has: p().locator('td.name', { hasText: new RegExp(`^${tracker}$`) }) }).first();
  return (await row.locator('td').nth(col).innerText()).trim();
}

await t.login('admin');
await t.clickLink('Administration', '#top-menu');
const before = await coreSummaryCount('Support', 'WT workflow viewer');
t.note('C00-before', `core summary, Support x WT workflow viewer before the copy: ${before}`);

// The copy screen, filled in the way the source half reads: copy Beta's Bug x Developer
// to Support x WT workflow viewer, leaving the target project as the screen offers it.
await toArea();
await t.clickLink('Copy', '#content .contextual');
await p().selectOption('#source_tracker_id', { label: 'Bug' });
await p().selectOption('#source_role_id', { label: 'Developer' });
await p().selectOption('#project_id_source', { label: 'Beta' });
await p().selectOption('#target_tracker_ids', [{ label: 'Support' }]);
await p().selectOption('#target_role_ids', [{ label: 'WT workflow viewer' }]);
const targetDefault = await p().locator('#project_id_target option:checked').allInnerTexts();
t.note('C01-target-default', `target project preselected: ${targetDefault.join(', ') || '(nothing)'}`);
await t.step('C01-copy-filled', 'Copy: source Bug / Developer / Beta, target Support / WT workflow viewer, target project left as offered', 'Target project not chosen yet, or a clear warning that Generic is the target', { fullPage: false });
await p().locator('#workflow_copy_form input[type=submit]').click();
const refusal = await p().locator('#project_id_target').evaluate(e => e.validationMessage);
t.note('C02-refused', `Copy with no target project: browser says "${refusal}", page ${p().url().replace(t.BASE, '')}`);
await t.step('C02-copy-refused', 'Press Copy without choosing a target project', 'Refused until a target is chosen', { fullPage: false });
await p().selectOption('#project_id_target', [{ label: 'Generic' }]);
await t.click('#workflow_copy_form input[type=submit]');
await t.step('C02-copy-done', 'Choose Generic as the target project, press Copy, accept the confirmation', 'A confirmation naming how many projects follow the generic workflow; a flash naming source, target and rules');
await t.clickLink('Administration', '#top-menu');
const after = await coreSummaryCount('Support', 'WT workflow viewer');
t.note('C03-after', `core summary, Support x WT workflow viewer after the copy: ${after} (was ${before})`);
await t.step('C03-core-summary', 'Look at Administration > Workflow > Summary', 'Shows what the copy did to the generic workflow');

// A matrix over two projects: Alpha (follows generic) and Beta (own) for Bug x Developer.
await toArea();
await t.clickLink('Summary', '#content .contextual');
await t.click(p().locator('#content table.list tbody tr', { hasText: 'Bug' }).first().locator('a').nth(1));
await t.step('M01-generic-matrix', 'Click the Bug x Developer count in the summary (Generic)', 'Generic matrix, editable');
// Make the project selector multiple with its (+) toggle, as core's own selectors work.
await t.click(p().locator('label[for=project_id] ~ .toggle-multiselect, #project_id ~ .toggle-multiselect').first());
await p().selectOption('#project_id', [{ label: 'Alpha' }, { label: 'Beta' }]);
await t.click(p().locator('#content form input[type=submit][value=Edit]').first());
await t.step('M02-two-projects', 'Toggle the project selector to multiple, pick Alpha and Beta, Edit', 'Cells that differ are (No change); a sentence says how many workflows one cell stands for');
const sentence = await t.text('#content .project-workflow-bulk-selection, #content p:has-text("stands for")');
t.note('M02-sentence', String(sentence));
const noChange = await p().locator('table.workflows select').count();
t.note('M02-dropdowns', `cells rendered as dropdowns: ${noChange}`);

// Row action "No" on New, then Undo.
const rowNew = p().locator('table.workflows tbody tr', { has: p().locator('td.name', { hasText: /^\s*New\s/ }) }).first();
const noLink = rowNew.locator('a', { hasText: /^No$/ }).first();
if (await noLink.count()) {
  // Since UX-12 the actions are in a small drop-down per header.
  const trigger = rowNew.locator('.drdn-trigger').first();
  if (await trigger.count()) {
    await t.click(trigger);
    await t.step('M03a-row-menu', 'Open the row actions of New (…)', 'Yes, No, (No change)', { fullPage: false });
  }
  await t.click(noLink);
  await t.step('M03-row-no', 'Click "No" next to the row New', 'Line above the matrix: cells changed, rules, Undo', { fullPage: false });
  const undo = p().locator('a, button', { hasText: /^Undo$/ }).first();
  if (await undo.count()) {
    await t.click(undo);
    await t.step('M04-undo', 'Click Undo', 'Cells put back', { fullPage: false });
  } else t.note('M04-undo', 'no Undo control visible');
} else t.note('M03-row-no', 'no row action "No" next to New');

// State action from the admin matrix: Alpha follows generic -> give own workflow, then return.
await p().selectOption('#project_id', [{ label: 'Alpha Sub' }]);
await t.click(p().locator('#content form input[type=submit][value=Edit]').first());
await t.step('M05-alpha-sub', 'Pick Alpha Sub only, Edit', 'Follows the generic workflow: the matrix says so and does not look like an empty workflow');
const give = p().locator('#content a', { hasText: 'Give own workflow (copy of the generic one)' }).first();
await t.click(give);
await t.step('M06-given', 'Give own workflow (copy of the generic one)', 'Flash, state Own workflow, the copied rules visible');
await t.click(p().locator('#content a', { hasText: 'Return to the generic workflow' }).first());
await t.step('M07-returned', 'Return to the generic workflow', 'Flash, state Follows the generic workflow');

// Save on a combination that follows the generic workflow: since UX-10 the
// grid is read-only, so there is nothing to tick and no Save.
const box = p().locator('table.workflows input[type=checkbox][name^="transitions"]:not([disabled])').first();
const save = p().locator('#content input[type=submit][value=Save]').first();
t.note('M08-readonly', `enabled boxes: ${await box.count()}, Save buttons: ${await save.count()}`);
if (await box.count() && await save.count()) {
  await box.check();
  await t.click(save);
}
await t.step('M08-save-inheriting', 'Look for a box to tick on the matrix of Alpha Sub (follows generic) and Save', 'Told nothing was saved and why, before or after');

// Permissions tab with Generic + Beta.
await p().selectOption('#project_id', [{ label: 'Generic' }, { label: 'Beta' }]).catch(() => {});
await t.click(p().locator('#content form input[type=submit][value=Edit]').first());
await t.clickLink('Fields permissions', '.tabs');
await t.step('M09-permissions-mixed', 'Generic and Beta together, Fields permissions', 'Differing cells marked (No change)');

await t.done();
