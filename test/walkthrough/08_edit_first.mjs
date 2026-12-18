// Walk 8: both workflow areas start on the edit screen, as core's own
// Administration -> Workflow does (Jan, 2026-12-18). Walked as a person: from
// My page, through the menus and the visible controls, next to core's own
// screen on the same installation. Typed addresses only to prove a refusal.
//
// WT_PHASE=before records the two landing screens and core's own on the code
// before the change, for the before/after pair; nothing else is walked then.
import { walk } from './lib.mjs';

const t = await walk('edit-first');
const p = () => t.page;
const PHASE = process.env.WT_PHASE || 'after';

const selected = async name => (await p().locator(`select[name="${name}"] option:checked`).allInnerTexts())
  .map(s => s.trim());
const contextual = async () => (await p().locator('#content .contextual a').allInnerTexts()).map(s => s.trim());
// The two matrices as tabs: text, address, selected (Jan's option B, 2026-12-18).
const innerTabs = async scope => p().locator(`${scope} div.tabs a`).evaluateAll(as => as.map(a =>
  `${a.textContent.trim()}${a.classList.contains('selected') ? ' [selected]' : ''} -> ${a.getAttribute('href')}`));
const crumbs = async () => p().locator('#content h2 a').evaluateAll(as => as.map(a => `${a.textContent.trim()} -> ${a.getAttribute('href')}`));

async function openProjectTab(projectName, tabText = /^Project-specific workflows$|^Projectspecifieke workflows$/) {
  await t.menu(/^Projects$|^Projecten$/, '#top-menu');
  await t.clickLink(new RegExp(`^${projectName}$`), '#content');
  if ((await t.menu(/^Settings$|^Instellingen$/, '#main-menu')) === false) return false;
  const tab = p().locator('.tabs a', { hasText: tabText }).first();
  if (!(await tab.count())) return false;
  await t.click(tab);
  return true;
}

// ------------------------------------------------------------- administrator
await t.login('admin');
await t.step('E00-home', 'Log in as admin', 'Home page');
await t.clickLink('Administration', '#top-menu');
await t.clickLink(/^Workflow$/, '#admin-menu');
await t.step('E01-core-workflow', 'Administration > Workflow (core), for comparison',
  'Core: tabs, Role and Tracker preselected, Edit, no matrix; Copy and Summary top right');

await t.clickLink('Project workflows', '#admin-menu');
await t.step('E02-landing', 'Administration > Project workflows',
  PHASE === 'before' ? 'Before the change: the summary' :
    'Edit screen: heading Project workflows, Project, Role, Tracker, Edit, no matrix; Copy, Summary, inventory, diagnostics, Redmine\'s own top right');
t.note('E02-controls', `selects: ${(await p().locator('#content form select').evaluateAll(s => s.map(e => e.name))).join(' ')}; ` +
  `contextual: ${(await contextual()).join(' | ')}; crumbs: ${(await crumbs()).join(' | ') || '(none)'}`);

if (PHASE !== 'before') {
  t.note('E02-defaults', `project=${await selected('project_id[]')} role=${await selected('role_id[]')} tracker=${await selected('tracker_id[]')}; ` +
    `matrix drawn: ${await t.has('#workflow_form')}`);

  // The landing's tabs: Status transitions selected, nothing carried; the
  // Fields permissions tab opens its own landing, and Edit that matrix.
  t.note('T01-admin-tabs', (await innerTabs('#content')).join(' | '));
  await t.clickLink('Fields permissions', '#content .tabs');
  await t.step('T02-admin-permissions-landing', 'On the landing, click the Fields permissions tab',
    'Fields permissions selected, the same selectors, no matrix, menu item current', {
      extra: { tabs: await innerTabs('#content'), matrix: await t.has('#workflow_form') } });
  await p().locator('select[name="project_id[]"]').selectOption({ label: 'Beta' });
  await p().locator('select[name="role_id[]"]').selectOption({ label: 'Developer' });
  await p().locator('select[name="tracker_id[]"]').selectOption({ label: 'Bug' });
  await t.click(p().locator('#content input[type=submit][value="Edit"]').first());
  await t.step('T03-admin-permissions-edit', 'Pick Beta, Developer, Bug and press Edit',
    'Project workflows » Beta » Fields permissions, the tabs carrying the selection', {
      extra: { tabs: await innerTabs('#content') } });
  await t.clickLink('Project workflows', '#admin-menu');

  // Pick Beta / Developer / Bug and press Edit.
  await p().locator('select[name="project_id[]"]').selectOption({ label: 'Beta' });
  await p().locator('select[name="role_id[]"]').selectOption({ label: 'Developer' });
  await p().locator('select[name="tracker_id[]"]').selectOption({ label: 'Bug' });
  await t.click(p().locator('#content input[type=submit][value="Edit"]').first());
  await t.step('E03-edit-beta', 'Pick Beta, Developer, Bug and press Edit',
    'Project workflows » Beta » Status transitions, the scope panel (own workflow), the editable matrix');
  const editUrl = p().url();
  await p().reload();
  await t.step('E04-reload', 'Reload the page', 'Same selection, same matrix', { shot: false,
    extra: { sameUrl: p().url() === editUrl, project: await selected('project_id[]'), role: await selected('role_id[]'), tracker: await selected('tracker_id[]') } });

  await t.clickLink('Fields permissions', '.tabs');
  await t.step('E05-permissions', 'Click the Fields permissions tab', 'Same selection, permissions matrix', {
    extra: { project: await selected('project_id[]'), role: await selected('role_id[]'), tracker: await selected('tracker_id[]') } });
  await t.clickLink('Status transitions', '.tabs');

  // Save from the edit screen: allow Feedback -> Closed and Save.
  const box = p().locator('#workflow_form input[type=checkbox][name$="[always]"]:not([disabled])').first();
  const boxName = await box.getAttribute('name');
  const was = await box.isChecked();
  await box.setChecked(!was);
  await t.click(p().locator('#workflow_form input[type=submit]').first());
  await t.step('E06-saved', `Toggle ${boxName} and Save`, 'Flash Successful update, back on the same selection with the change kept', {
    extra: { kept: (await p().locator(`input[type=checkbox][name="${boxName}"]`).first().isChecked()) === !was,
      project: await selected('project_id[]'), role: await selected('role_id[]'), tracker: await selected('tracker_id[]') } });
  await p().locator(`input[type=checkbox][name="${boxName}"]`).first().setChecked(was);
  await t.click(p().locator('#workflow_form input[type=submit]').first());

  // The summary, from the contextual area, and back into the edit screen.
  await t.clickLink('Summary', '#content .contextual');
  await t.step('E07-summary', 'Click Summary top right', 'Project workflows » Summary, menu item current');
  t.note('E07-crumbs', (await crumbs()).join(' | '));
  await p().locator('select[name="project_id[]"]').selectOption({ label: 'Beta' });
  await t.click(p().locator('#content input[type=submit]').first());
  const count = p().locator('#content table.list tbody tr', { hasText: 'Bug' }).first().locator('a').nth(1);
  await t.click(count);
  await t.step('E08-count-into-edit', 'Pick Beta, Apply, click the Bug x Developer count',
    'The edit screen with Beta, Developer and Bug selected and the matrix drawn', {
      extra: { project: await selected('project_id[]'), role: await selected('role_id[]'), tracker: await selected('tracker_id[]') } });
  await p().goBack();
  await t.step('E09-back', 'Browser back', 'The summary again, Beta still selected', { shot: false,
    extra: { project: await selected('project_id[]') } });

  await t.clickLink('Project workflows', '#content h2');
  await t.step('E10-crumb-home', 'Click Project workflows in the heading', 'The landing again: selectors, no matrix', { shot: false });

  for (const [id, text] of [['E11-copy', 'Copy'], ['E12-inventory', 'Workflow inventory'], ['E13-diagnostics', 'diagnostics']]) {
    await t.click(p().locator('#content .contextual a', { hasText: text }).first());
    await t.step(id, `Click ${text} top right`, 'That page, menu item current, its heading leads back to the edit screen', {
      shot: id === 'E11-copy', extra: { crumbs: await crumbs() } });
    await t.clickLink('Project workflows', '#content h2');
  }

  // Core's own screen leads here, and lands on the same edit screen.
  await t.clickLink(/^Workflow$/, '#admin-menu');
  await t.click(p().locator('#content .contextual a', { hasText: 'Project workflows' }).first());
  await t.step('E14-from-core', 'From core\'s Workflow, click Project workflows top right', 'The edit screen, as the menu opens it', { shot: false });
}

// ------------------------------------------------------------- project manager
await t.login('wt-manager');
await openProjectTab('Alpha');
await t.step('P01-tab', 'wt-manager: Projects > Alpha > Settings > Project-specific workflows',
  PHASE === 'before' ? 'Before the change: the per-tracker list' :
    'Edit screen: Role and Tracker of Alpha, Edit, no matrix; Summary top right');

if (PHASE !== 'before') {
  const tabScope = '#tab-content-project_workflows';
  t.note('T04-project-tabs', (await innerTabs(tabScope)).join(' | '));
  await t.clickLink('Fields permissions', `${tabScope} .tabs`);
  await t.step('T05-project-permissions-landing', 'On the tab, click the Fields permissions tab',
    'The same tab, Fields permissions selected, Role and Tracker, Edit, no matrix, Settings current', {
      extra: { tabs: await innerTabs(tabScope), matrix: await t.has('#workflow_form') } });
  await p().locator(`${tabScope} select[name=role_id]`).selectOption({ label: 'Developer' });
  await p().locator(`${tabScope} select[name=tracker_id]`).selectOption({ label: 'Bug' });
  await t.click(p().locator(`${tabScope} input[type=submit][value="Edit"]`).first());
  await t.step('T06-project-permissions-edit', 'Pick Developer and Bug, Edit',
    'Settings » Project-specific workflows » Bug · Developer » Fields permissions', {
      extra: { tabs: await innerTabs('#content') } });
  await openProjectTab('Alpha');

  t.note('P01-controls', `role options: ${(await p().locator('#tab-content-project_workflows select[name=role_id] option').allInnerTexts()).join(' | ')}; ` +
    `tracker options: ${(await p().locator('#tab-content-project_workflows select[name=tracker_id] option').allInnerTexts()).join(' | ')}; ` +
    `defaults: ${await selected('role_id')} / ${await selected('tracker_id')}`);
  await p().locator('#tab-content-project_workflows select[name=role_id]').selectOption({ label: 'Developer' });
  await p().locator('#tab-content-project_workflows select[name=tracker_id]').selectOption({ label: 'Bug' });
  await t.click(p().locator('#tab-content-project_workflows input[type=submit][value="Edit"]').first());
  await t.step('P02-edit', 'Pick Developer and Bug, Edit',
    'Settings » Project-specific workflows » Bug · Developer » Status transitions; selects show the pair; state Follows the generic workflow with the actions; generic rules read-only', {
      extra: { role: await selected('role_id'), tracker: await selected('tracker_id') } });

  await t.click(p().locator('.project-workflow-scope a', { hasText: 'Give own workflow (copy' }).first());
  await t.step('P03-taken-over', 'Give own workflow (copy of the generic one), confirm',
    'Flash, state Own workflow, editable matrix, selection unchanged', {
      extra: { role: await selected('role_id'), tracker: await selected('tracker_id') } });

  await p().locator('select[name=tracker_id]').selectOption({ label: 'Feature' });
  await t.click(p().locator('#content input[type=submit][value="Edit"]').first());
  await t.step('P04-switch', 'Pick Feature in the Tracker select above the matrix, Edit', 'Feature · Developer, follows the generic workflow', {
    extra: { role: await selected('role_id'), tracker: await selected('tracker_id') } });

  await t.clickLink('Fields permissions', '.tabs');
  await t.step('P05-permissions', 'Fields permissions tab', 'Same pair, permissions', { shot: false,
    extra: { role: await selected('role_id'), tracker: await selected('tracker_id') } });
  await p().locator('select[name=tracker_id]').selectOption({ label: 'Bug' });
  await t.click(p().locator('#content input[type=submit][value="Edit"]').first());
  await t.step('P06-permissions-switch', 'Pick Bug, Edit, on the permissions tab', 'Bug · Developer field permissions: stays on the permissions tab', { shot: false,
    extra: { onPermissions: p().url().includes('/workflow/permissions') } });

  await t.clickLink('Summary', '#content .contextual');
  await t.step('P07-summary', 'Click Summary top right', 'Settings » Project-specific workflows » Summary: the per-tracker list, Settings current');
  await t.click(p().locator('xpath=//table[contains(@class,"project-workflow-settings")]//tr[contains(@class,"project-workflow-row")][td[contains(@class,"name")]//a[normalize-space()="Developer"]][preceding-sibling::tr[contains(@class,"group")][1]//span[contains(@class,"name")][normalize-space()="Bug"]]//td[contains(@class,"name")]//a').first());
  await t.step('P08-summary-into-edit', 'Click Developer under Bug in the summary', 'The edit screen with Developer and Bug selected', { shot: false,
    extra: { role: await selected('role_id'), tracker: await selected('tracker_id') } });

  await t.clickLink(/^Project-specific workflows$/, '#content h2');
  await t.step('P09-crumb-tab', 'Click Project-specific workflows in the heading', 'The tab: selectors, no matrix, tab marked', { shot: false });

  // Alpha Sub has the same trackers; Gamma has no issue tracking.
  const gamma = await openProjectTab('Gamma');
  await t.step('P10-gamma', 'Projects > Gamma > Settings', 'No Project-specific workflows tab', { shot: false, extra: { tab: gamma } });

  // ----------------------------------------------------------- viewer
  await t.login('wt-viewer');
  await openProjectTab('Beta');
  await t.step('V01-tab', 'wt-viewer: Beta > Settings > Project-specific workflows', 'Tabs, selectors and Summary, no actions', {
    extra: { tabs: await innerTabs('#tab-content-project_workflows') } });
  await t.clickLink('Fields permissions', '#tab-content-project_workflows .tabs');
  await t.step('T07-viewer-permissions-landing', 'wt-viewer: the Fields permissions tab', 'Fields permissions selected, no matrix', {
    shot: false, extra: { tabs: await innerTabs('#tab-content-project_workflows') } });
  await t.clickLink('Status transitions', '#tab-content-project_workflows .tabs');
  await p().locator('#tab-content-project_workflows select[name=role_id]').selectOption({ label: 'Developer' });
  await p().locator('#tab-content-project_workflows select[name=tracker_id]').selectOption({ label: 'Bug' });
  await t.click(p().locator('#tab-content-project_workflows input[type=submit][value="Edit"]').first());
  await t.step('V02-matrix', 'Developer, Bug, Edit', 'Beta\'s own workflow read-only, no Save, no take-over or give-back actions', {
    extra: { save: await t.has('#workflow_form'), actions: await t.has('.project-workflow-scope-actions a') } });
  await t.clickLink('Summary', '#content .contextual');
  await t.step('V03-summary', 'Summary', 'The per-tracker list, read-only', { shot: false });

  // ----------------------------------------------------------- refused
  for (const login of ['wt-reporter', 'wt-outsider']) {
    await t.login(login);
    const tab = await openProjectTab('Alpha').catch(() => false);
    await t.step(`R-${login}-tab`, `${login}: Projects > Alpha (> Settings)`, 'No Project-specific workflows tab', { shot: false, extra: { tab } });
    const code = await t.go('/projects/wt-alpha/workflow/summary');
    await t.step(`R-${login}-summary-url`, `${login}: typed address of Alpha's summary`, '403 for a member, 403/404 for an outsider', {
      shot: false, extra: { status: code } });
    const admin = await t.go('/project_workflow_rules/edit');
    await t.step(`R-${login}-admin-url`, `${login}: typed address of Administration > Project workflows`, '403', { shot: false, extra: { status: admin } });
  }

  // ----------------------------------------------------------- Dutch
  await t.login('wt-beheerder', { lang: 'nl' });
  await openProjectTab('Alpha');
  await t.step('NL01-tab', 'wt-beheerder (Dutch): Alpha > Instellingen > Projectspecifieke workflows', 'The tab in Dutch: Rol, Tracker, Bewerken, Samenvatting');
  await t.click(p().locator('#tab-content-project_workflows input[type=submit]').first());
  await t.step('NL02-matrix', 'Bewerken', 'The matrix head in Dutch', { shot: false });
  await t.click(p().locator('#content .contextual a').last());
  await t.step('NL03-summary', 'Samenvatting', 'The summary in Dutch', { shot: false });
}

await t.done();
