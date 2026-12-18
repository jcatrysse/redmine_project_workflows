// Walk 2: project settings -> Project-specific workflows (the tab called
// "Workflow" until UX-20), as the manager, the viewer and the
// roles that must be refused. Starts on My page each time and moves by the
// visible controls; typed addresses are only used to prove a refusal.
import { walk } from './lib.mjs';

const t = await walk('project');
const p = () => t.page;

async function openSettingsTab(projectName) {
  await t.menu(/^Projects$|^Projecten$/, '#top-menu');
  await t.clickLink(new RegExp(`^${projectName}$`), '#content');
  const settings = p().locator('#main-menu a, .flyout-menu a', { hasText: /^Settings$|^Instellingen$/ });
  if (!(await settings.count())) return false;
  if ((await t.menu(/^Settings$|^Instellingen$/, '#main-menu')) === false) return false;
  const tab = p().locator('.tabs a', { hasText: /^Project-specific workflows$|^Projectspecifieke workflows$/ }).first();
  if (!(await tab.count())) return false;
  await t.click(tab);
  // The tab opens on the edit screen since 2026-12-18; this walk works from
  // its per-tracker Summary, one of the tab's contextual links.
  await t.clickLink(/Summary|Samenvatting/, '#content .contextual');
  return true;
}

// Finds the line of a tracker and role on the tab: since UX-13 the lines are
// grouped under a row per tracker, and the role's name is the link.
const row = (tracker, role) => p().locator(`xpath=//table[contains(@class,"project-workflow-settings")]//tr[contains(@class,"project-workflow-row")][td[contains(@class,"name")]//a[normalize-space()="${role}"]][preceding-sibling::tr[contains(@class,"group")][1]//span[contains(@class,"name")][normalize-space()="${tracker}"]]`).first();
const cell = (tracker, role, kind) => row(tracker, role).locator(`td.project-workflow-${kind}`);
// The INV-3 actions are in the matrix head since UX-13: open the matrix, then act.
async function headAction(tracker, role, text) {
  await t.click(row(tracker, role).locator('td.name a').first());
  await t.click(p().locator('.project-workflow-scope a', { hasText: text }).first());
}

// ---------------------------------------------------------------- manager
await t.login('wt-manager');
await t.step('P01-home', 'Log in as wt-manager (Manager + WT workflow manager in Alpha)', 'My page');
await openSettingsTab('Alpha');
await t.step('P02-tab', 'Projects > Alpha > Settings > Workflow > Summary', 'One line per tracker and role, all follow the generic workflow');
t.note('P02-tabs', `settings tabs: ${(await p().locator('.tabs a').allInnerTexts()).join(' | ')}`);
t.note('P02-rows', `rows: ${(await p().locator('table.project-workflow-settings tbody tr').count())}`);

// Look before taking over: the generic workflow of Bug x Developer, read-only.
await t.click(cell('Bug', 'Developer', 'transitions').locator('a').first());
await t.step('P03-readonly-generic', 'Click the count of Bug x Developer before taking it over', 'Generic shown read-only');
await t.clickLink('Summary', '#content .contextual');
await t.step('P04-back', 'Click Summary in the contextual menu of the matrix', 'Back on the summary');

// Take over Bug x Developer transitions as a copy, from the matrix head.
await headAction('Bug', 'Developer', 'Give own workflow (copy');
await t.step('P05-enabled-copy', 'Open Bug x Developer, Give own workflow (copy of the generic one) in its head', 'Confirmation, flash, state Own workflow');
await t.step('P06-own-matrix', 'The own transitions matrix', 'Editable grid with the copied rules');
// Remove New -> Rejected and New -> Resolved, as a manager making it stricter.
const statusIds = await p().evaluate(() => {
  const ids = {};
  document.querySelectorAll('table.workflows thead td, table.workflows thead th').forEach(() => {});
  document.querySelectorAll('input[type=checkbox][name^="transitions"]').forEach(cb => {
    const m = cb.name.match(/transitions\[(\d+)\]\[(\d+)\]\[always\]/);
    if (m) ids[`${m[1]}-${m[2]}`] = cb.checked;
  });
  return ids;
});
t.note('P06-cells', `checked always cells: ${Object.entries(statusIds).filter(([, v]) => v).map(([k]) => k).join(' ')}`);
for (const key of ['1-3', '1-6']) {
  const [from, to] = key.split('-');
  const cb = p().locator(`input[type=checkbox][name="transitions[${from}][${to}][always]"]`).first();
  if (await cb.count() && await cb.isChecked()) await cb.uncheck();
}
await t.click(p().locator('#content input[type=submit][value="Save"], #content button', { hasText: 'Save' }).first()
  .or(p().locator('#content input[type=submit][value="Save"]')).first());
await t.step('P07-saved', 'Untick New->Resolved and New->Rejected, Save', 'Flash "Successful update", grid keeps the change');

// Back to the tab and to the field permissions.
await t.clickLink('Fields permissions', '.tabs');
await t.step('P08-permissions-inherits', 'Click Fields permissions tab', 'Follows generic, read-only, with actions');
const permGive = p().locator('.project-workflow-scope a', { hasText: 'Give own workflow' }).first();
await t.click(permGive);
await t.step('P09-permissions-own', 'Give own workflow from the matrix head', 'Lands back on the permissions matrix, now editable');
// Due date read-only and Customer ref required, for status New.
const dueNew = p().locator('select[name="permissions[1][due_date]"]').first();
if (await dueNew.count()) await dueNew.selectOption('readonly');
const cfId = await p().evaluate(() => {
  const s = [...document.querySelectorAll('select[name^="permissions[1]["]')].find(e => /permissions\[1\]\[\d+\]/.test(e.name));
  return s ? s.name.match(/permissions\[1\]\[(\d+)\]/)[1] : null;
});
if (cfId) await p().locator(`select[name="permissions[1][${cfId}]"]`).selectOption('required');
t.note('P10-cf', `custom field select for New found: ${cfId}`);
await t.click(p().locator('#content input[type=submit][value="Save"]').first());
await t.step('P10-permissions-saved', 'Due date read-only and WT Customer ref required for New, Save', 'Saved, values kept');

// Compare and the diagram, from the matrix head.
await t.clickLink('Status transitions', '.tabs');
await t.clickLink('Compare with the generic workflow', '#content .contextual');
await t.step('P11-compare', 'Compare with the generic workflow from the transitions matrix', 'Two removed transitions listed as only in generic');
await t.clickLink('Open this workflow', '#content .contextual');
await t.clickLink('Workflow diagram', '#content .contextual');
await t.step('P12-graph', 'Open the Workflow diagram', 'Boxes and arrows for Bug, roles shown');

// Back to the tab via the visible links.
const backLinks = await p().locator('#content a', { hasText: /Settings|Workflow/ }).allInnerTexts();
t.note('P12-back', `links on the diagram page mentioning Settings/Workflow: ${backLinks.join(' | ')}`);
await openSettingsTab('Alpha');
await t.step('P13-tab-after', 'Projects > Alpha > Settings > Workflow again', 'Bug x Developer: own workflow for both kinds');

// Own empty, then back to generic, on Support x Reporter, from its matrix head.
await headAction('Support', 'Reporter', 'Give own empty workflow');
await t.step('P14-own-empty', 'Open Support x Reporter, Give own empty workflow', 'State Own empty workflow');
await t.click(p().locator('.project-workflow-scope a', { hasText: 'Return to the generic workflow' }).first());
await t.step('P15-returned', 'Return to the generic workflow on Support x Reporter', 'State Follows the generic workflow');
await t.clickLink('Summary', '#content .contextual');
await t.step('P15b-tab', 'Summary in the contextual menu', 'Back on the summary, Support x Reporter follows the generic workflow');

// A save that changes nothing.
await t.click(cell('Bug', 'Developer', 'transitions').locator('a').first());
await t.click(p().locator('#content input[type=submit][value="Save"]').first());
await t.step('P16-save-unchanged', 'Open Bug x Developer and Save without changing anything', 'Says nothing changed');

// Alpha Sub: nothing inherited from Alpha.
await openSettingsTab('Alpha Sub');
await t.step('P17-subproject', 'Projects > Alpha Sub > Settings > Workflow', 'Follows generic everywhere: nothing inherited from Alpha');

// Gamma: issue tracking off.
const gammaHasTab = await openSettingsTab('Gamma');
await t.step('P18-gamma', 'Projects > Gamma > Settings (issue tracking off)', 'No Workflow tab', { extra: { workflowTab: gammaHasTab } });

// Narrow widths of the tab and the matrix (recorded, not necessarily shot).
for (const w of [1024, 400]) {
  await p().setViewportSize({ width: w, height: 900 });
  await openSettingsTab('Alpha');
  await t.step(`P19-tab-${w}`, `Workflow tab at ${w}px`, 'Readable, no horizontal page scroll');
  await t.click(cell('Bug', 'Developer', 'transitions').locator('a').first());
  await t.step(`P20-matrix-${w}`, `Own matrix at ${w}px`, 'Readable, no horizontal page scroll');
}
await p().setViewportSize({ width: t.WIDTH, height: 900 });

// ---------------------------------------------------------------- viewer
await t.login('wt-viewer');
const viewerTab = await openSettingsTab('Alpha');
await t.step('V01-tab', 'wt-viewer: Projects > Alpha > Settings > Workflow', 'Tab read-only: states and counts, no actions', { extra: { workflowTab: viewerTab } });
t.note('V01-settings-tabs', `settings tabs for viewer: ${(await p().locator('.tabs a').allInnerTexts()).join(' | ')}`);
if (viewerTab) {
  await t.click(cell('Bug', 'Developer', 'transitions').locator('a').first());
  await t.step('V02-matrix', 'Open Bug x Developer', 'Own workflow shown read-only, no Save');
  await t.clickLink('Compare with the generic workflow', '#content .contextual');
  await t.step('V03-compare', 'Compare', 'Differences, no actions');
}
// The manager-only actions by URL: a bookmarked POST is not possible by link,
// so check that the matrix PATCH is refused.
const csrf = await p().locator('meta[name=csrf-token]').getAttribute('content').catch(() => null);
const patch = await p().request.fetch(`${t.BASE}/projects/wt-alpha/workflow/transitions?tracker_id=1&role_id=4`, {
  method: 'PATCH', headers: { 'X-CSRF-Token': csrf || '' }, form: { 'transitions[1][2][always]': '0' } });
t.note('V04-patch', `viewer PATCH of a transition: HTTP ${patch.status()}`);

// ---------------------------------------------------------------- refused
for (const login of ['wt-dev', 'wt-reporter', 'wt-outsider']) {
  await t.login(login);
  const tab = await openSettingsTab('Alpha').catch(() => false);
  await t.step(`R-${login}-settings`, `${login}: Projects > Alpha (> Settings)`, 'No Workflow tab, no settings link if no other setting', { extra: { workflowTab: tab } });
  const code = await t.go('/projects/wt-alpha/workflow/transitions?tracker_id=1&role_id=4');
  await t.step(`R-${login}-url`, `${login}: typed URL of the Alpha matrix`, '403 for a member, 404 for a non-member', { extra: { status: code } });
}

// ---------------------------------------------------------------- Dutch
await t.login('wt-beheerder');
await openSettingsTab('Alpha');
await t.step('NL01-tab', 'wt-beheerder (Dutch): Projecten > Alpha > Instellingen > Workflow', 'Tab in Dutch');
await t.click(cell('Bug', 'Developer', 'transitions').locator('a').first());
await t.step('NL02-matrix', 'Open Bug x Developer in Dutch', 'Matrix head in Dutch');
await t.click(p().locator('#content .contextual a').nth(1));
await t.step('NL03-compare', 'Compare, Dutch', 'Comparison in Dutch');

await t.done();
