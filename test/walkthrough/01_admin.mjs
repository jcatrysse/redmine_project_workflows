// Walk 1: an administrator finds and uses the plugin's administration area,
// starting from My page and moving by visible controls only.
import { walk } from './lib.mjs';

const t = await walk('admin');
const p = () => t.page;

await t.login('admin');
await t.step('A01-home', 'Log in as admin', 'Lands on the home page or My page');

await t.clickLink('Administration', '#top-menu');
await t.step('A02-administration', 'Click Administration in the top menu',
  'Project workflows listed in the admin menu, near Workflow');
const adminMenu = await p().locator('#admin-menu a').allInnerTexts();
t.note('A02-menu', `admin menu: ${adminMenu.map(s => s.trim()).join(' | ')}`);

// Core's own workflow screen first: this is where a Redmine admin goes.
await t.clickLink('Workflow', '#admin-menu');
await t.step('A03-core-workflow', 'Click Workflow (core)', 'Core screen, with a link across to project workflows');
const coreContextual = await p().locator('#content .contextual a').allInnerTexts();
t.note('A03-contextual', `core contextual links: ${coreContextual.map(s => s.trim()).join(' | ')}`);

await t.clickLink('Summary', '#content .contextual');
await t.step('A04-core-summary', 'Click Summary on the core screen', 'Core summary');

// The cross link from core to the plugin.
const cross = p().locator('#content .contextual a', { hasText: /project/i }).first();
if (await cross.count()) {
  await t.click(cross);
  await t.step('A05-cross-link', 'Follow the cross link from core to the project workflows', 'Plugin area');
} else {
  t.note('A05-cross-link', 'no link to project workflows on the core summary');
  await t.clickLink('Project workflows', '#admin-menu');
}

await t.clickLink('Project workflows', '#admin-menu');
await t.step('A06-plugin-landing', 'Click Project workflows in the admin menu', 'Edit screen, menu item current, title names page');
// The summary is one of the area's contextual links since 2026-12-18.
await t.clickLink('Summary', '#content .contextual');
await t.step('A06-plugin-summary', 'Click Summary top right', 'Summary, menu item still current');

// Summary with a project selected.
const sel = p().locator('select#project_id, select[name="project_id[]"]').first();
if (await sel.count()) {
  const opts = await sel.locator('option').allInnerTexts();
  t.note('A06-selector', `project selector options: ${opts.map(s => s.trim()).join(' | ')}`);
  await sel.selectOption({ label: 'Beta' }).catch(() => {});
  await t.click('#content input[type=submit]');
  await t.step('A07-summary-beta', 'Pick Beta in the selector and Apply', 'Counts are Beta\'s');
}

// Click a count to open the matrix.
await t.click(p().locator('#content table.list tbody a').first());
await t.step('A08-matrix-from-count', 'Click a count in the summary', 'Transitions matrix for that tracker and role');

// The tabs.
await t.clickLink('Fields permissions', '.tabs');
await t.step('A09-permissions-tab', 'Click the Fields permissions tab', 'Permissions matrix, same selection');
await t.clickLink('Status transitions', '.tabs');

// Contextual links of the area, each from the summary, coming back by the
// heading link (the breadcrumb) as a person would.
for (const [id, text, expected] of [
  ['A10-inventory', 'Workflow inventory', 'Which projects run their own workflow'],
  ['A11-diagnostics', 'diagnostics', 'What this Redmine is and whether the plugin still matches'],
  ['A12-copy', 'Copy', 'Copy a workflow to other projects'],
]) {
  await t.clickLink('Project workflows', '#admin-menu');
  await t.click(p().locator('#content .contextual a', { hasText: text }).first());
  await t.step(id, `Click ${text} in the contextual menu of the summary`, expected);
  const ctx = await p().locator('#content .contextual a').allInnerTexts();
  const h2links = await p().locator('#content h2 a').allInnerTexts();
  t.note(id + '-nav', `contextual: ${ctx.map(s => s.trim()).join(' | ') || '(none)'}; heading links: ${h2links.join(' | ') || '(none)'}`);
}

// Inventory: show all, then the open link.
await t.clickLink('Project workflows', '#admin-menu');
await t.click(p().locator('#content .contextual a', { hasText: 'Workflow inventory' }).first());
const showAll = p().locator('#content a', { hasText: 'Show every project' }).first();
if (await showAll.count()) {
  await t.click(showAll);
  await t.step('A14-inventory-all', 'Show every project, tracker and role', 'Full inventory');
} else {
  await t.click(p().getByLabel('Only projects with their own workflow'));
  await t.click('#content input[type=submit]');
  await t.step('A14-inventory-all', 'Untick "Only projects with their own workflow" and Apply', 'Full inventory');
}
const firstOpen = p().locator('#content table.list tbody td a').first();
const label = (await firstOpen.innerText()).trim();
await t.click(firstOpen);
await t.step('A15-inventory-open', `Click "${label}" in the inventory`, 'The matrix of that line');

// Edit matrix with a multi selection, as the usage docs describe.

// Plugin settings: Administration -> Plugins -> Configure.
await t.clickLink('Plugins', '#admin-menu');
await t.step('A17-plugins', 'Click Plugins', 'Project Workflows listed with Configure');
const row = p().locator('tr', { hasText: 'Redmine Project Workflows' }).first();
await t.click(row.locator('a', { hasText: 'Configure' }));
await t.step('A18-settings', 'Configure', 'Plugin settings, labelled, with a way back');

// Roles: where the two permissions are granted.
await t.clickLink('Roles and permissions', '#admin-menu');
await t.clickLink('Developer', '#content table');
await t.step('A19-role-edit', 'Edit Developer role', 'The two permissions under Issue tracking');
const permLabels = await p().locator('fieldset', { hasText: 'Issue tracking' }).first().locator('label').allInnerTexts();
t.note('A19-perms', `issue tracking permissions: ${permLabels.map(s => s.trim()).join(' | ')}`);
await t.clickLink('Roles and permissions', '#admin-menu');
const perm = p().locator('#content .contextual a', { hasText: 'Permissions report' }).first();
if (await perm.count()) {
  await t.click(perm);
  await t.step('A20-permissions-report', 'Permissions report', 'Plugin permissions in the report');
}

await t.done();
