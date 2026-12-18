// Walk 6 (combined installation only): where this plugin meets its neighbours.
//  - redmine_itil_priority adds Impact and Urgency to core's Fields permissions
//    (Jan's decision q3 of 2026-10-07 restored them there). What happens to a
//    generic Impact rule in a project that runs its own field permissions?
//  - redmine_custom_workflows adds a "Custom workflows" settings tab beside ours.
// Says SKIP and exits on an installation without those plugins.
import { walk } from './lib.mjs';

const t = await walk('neighbours');
const p = () => t.page;

await t.login('admin');
await t.clickLink('Administration', '#top-menu');
await t.clickLink('Plugins', '#admin-menu');
const plugins = await p().locator('#content table.list').innerText();
const itil = /ITIL|itil/.test(plugins);
const cw = /Custom workflows/i.test(plugins);
t.note('N00', `redmine_itil_priority: ${itil}, redmine_custom_workflows: ${cw}`);
if (!itil && !cw) { console.log('SKIP no neighbour installed'); await t.done(); process.exit(0); }

if (itil) {
  // Generic: Impact required for New, Bug x Developer, on core's screen.
  await t.clickLink('Workflow', '#admin-menu');
  await t.clickLink('Fields permissions', '.tabs');
  await p().selectOption('#role_id', { label: 'Developer' });
  await p().selectOption('#tracker_id', { label: 'Bug' });
  await t.click(p().locator('#content form input[type=submit][value=Edit]').first());
  const impactNew = p().locator('select[name="permissions[1][impact_id]"]');
  t.note('N01-impact-row', `Impact row on core Fields permissions: ${await impactNew.count()}`);
  if (await impactNew.count()) {
    await impactNew.selectOption('required');
    await t.click(p().locator('#workflow_form input[type=submit]').first());
  }
  await t.step('N01-core-impact-required', 'Core Workflow > Fields permissions, Bug x Developer: Impact required for New, Save', 'Saved for the generic workflow');

  // The plugin's own administration matrix for Beta (own field permissions).
  await t.clickLink('Project workflows', '#admin-menu');
  await t.clickLink('Summary', '#content .contextual');
  await t.click(p().locator('#content table.list tbody tr', { hasText: 'Bug' }).first().locator('a').nth(1));
  await t.clickLink('Fields permissions', '.tabs');
  await p().selectOption('#project_id', { label: 'Beta' });
  await t.click(p().locator('#content form input[type=submit][value=Edit]').first());
  const rows = (await p().locator('table.workflows td.name, table td.name').allInnerTexts()).map(s => s.trim());
  t.note('N02-rows', `rows on the plugin's Fields permissions for Beta: ${rows.join(' | ')}`);
  await t.step('N02-plugin-permissions-beta', 'Project workflows > Fields permissions, Beta, Bug x Developer', 'Impact and Urgency rows, as on core\'s screen');

  // Turn ITIL priority on for Beta and Alpha Sub, as their manager would (Settings > Project > Modules).
  for (const project of ['Beta', 'Alpha Sub']) {
    await t.clickLink('Projects', '#top-menu');
    await t.clickLink(new RegExp(`^${project}$`), '#content');
    await t.clickLink('Settings', '#main-menu');
    const box = p().locator('label', { hasText: 'ITIL priority' }).locator('input[type=checkbox]').first();
    if (await box.count()) { await box.check(); await t.click(p().locator('#tab-content-info input[type=submit], #tab-content-modules input[type=submit]').first()); }
  }

  // The effect, as the developer.
  await t.login('wt-dev');
  for (const [project, subject, id] of [['Alpha Sub', 'Alpha Sub sync error', 'N03-alpha-sub'], ['Beta', 'Beta upload rejected', 'N04-beta']]) {
    await t.clickLink('Projects', '#top-menu');
    await t.clickLink(new RegExp(`^${project}$`), '#content');
    await t.clickLink('Issues', '#main-menu');
    await t.clickLink(subject, 'table.issues');
    await t.click(p().locator('#content .contextual a', { hasText: /^Edit$/ }).first());
    const lab = p().locator('label', { hasText: /^Impact/ }).first();
    const present = await lab.count();
    const required = present ? (await lab.locator('.required').count()) > 0 : null;
    t.note(id, `${project}: Impact field present ${present}, required ${required}`);
    await t.step(id, `wt-dev edits "${subject}" (${project})`, project === 'Beta'
      ? 'Beta runs its own field permissions: whatever applies to Impact, a screen says so'
      : 'Alpha Sub follows the generic workflow: Impact required');
  }

  // What the project screens say about it, as Beta's manager.
  await t.login('wt-manager');
  await t.clickLink('Projects', '#top-menu');
  await t.clickLink(/^Beta$/, '#content');
  await t.clickLink('Settings', '#main-menu');
  await t.clickLink(/^Project-specific workflows$/, '.tabs');
  await t.clickLink('Summary', '#content .contextual');
  // Grouped by tracker since UX-13: the Developer line under the Bug group.
  const row = p().locator('xpath=//table[contains(@class,"project-workflow-settings")]//tr[contains(@class,"project-workflow-row")][td[contains(@class,"name")]//a[normalize-space()="Developer"]][preceding-sibling::tr[contains(@class,"group")][1]//span[contains(@class,"name")][normalize-space()="Bug"]]').first();
  await t.click(row.locator('td.project-workflow-permissions a').first());
  const prow = (await p().locator('td.name').allInnerTexts()).map(s => s.trim());
  t.note('N05-rows', `rows on Beta's own Fields permissions: ${prow.join(' | ')}`);
  await t.step('N05-project-permissions', 'Beta > Settings > Project-specific workflows > Bug x Developer field permissions', 'Impact and Urgency rows, or a sentence saying they follow / do not follow the generic rule');
  await t.clickLink('Compare with the generic workflow', '#content .contextual');
  await t.step('N06-compare', 'Compare with the generic workflow', 'Lists Impact required for New as only in the generic workflow');
}

if (cw) {
  await t.login('admin');
  await t.clickLink('Projects', '#top-menu');
  await t.clickLink(/^Beta$/, '#content');
  await t.clickLink('Settings', '#main-menu');
  const tabs = (await p().locator('.tabs a').allInnerTexts()).map(s => s.trim()).filter(Boolean);
  t.note('N07-tabs', `settings tabs (admin): ${tabs.join(' | ')}`);
  await t.step('N07-settings-tabs', 'Beta > Settings as admin, with redmine_custom_workflows installed', 'Two workflow tabs whose names say how they differ', { fullPage: false });
}
await t.done();
