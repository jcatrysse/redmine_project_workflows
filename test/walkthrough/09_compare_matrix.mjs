// Walk 9: the comparison as a coloured matrix, and the administration area's
// Diagram and Compare links for a selection that names one workflow (Jan,
// 2026-12-18). Scenarios: docs/audit/compare-matrix-2026-12-18.md. Walked as a
// person, through the menus and visible controls; typed addresses only to prove
// a refusal.
//
// A10-A13 (2026-12-19): Role = all and a role or tracker the project does not
// use, the selections whose links answered 404; every link the admin steps
// follow records the HTTP status it got. Scenarios:
// docs/audit/admin-graph-roles-2026-12-19.md.
//
// WT_PHASE=before records Beta's two comparison pages on the code before the
// change, for the before/after pair; nothing else is walked then.
import { walk } from './lib.mjs';

const t = await walk('compare-matrix');
const p = () => t.page;
const PHASE = process.env.WT_PHASE || 'after';
const TAB = '#tab-content-project_workflows';

const contextual = async () => (await p().locator('#content .contextual a').allInnerTexts()).map(s => s.trim());
// What the comparison draws: how many cells of each kind, and the legend.
const matrix = async () => p().evaluate(() => {
  const cells = sel => document.querySelectorAll(`table.project-workflow-comparison-matrix ${sel}`).length;
  const legend = document.querySelector('.project-workflow-compare-legend');
  const list = document.querySelector('fieldset.project-workflow-comparison-list');
  return {
    grids: [...document.querySelectorAll('table.project-workflow-comparison-matrix')].map(table => table.className
      .replace(/.*(transitions-\w+|fields_permissions).*/, '$1')),
    onlyHere: cells('td.diff_in'), onlyGeneric: cells('td.diff_out'), both: cells('span.project-workflow-compare-both'),
    struckValues: cells('td del.diff_out'),
    legend: legend ? legend.textContent.replace(/\s+/g, ' ').trim() : null,
    listFolded: list ? list.classList.contains('collapsed') : null,
    message: (document.querySelector('#content p.nodata') || {}).textContent || null,
  };
});

async function openProjectTab(projectName) {
  await t.menu(/^Projects$|^Projecten$/, '#top-menu');
  const listed = p().locator('#content a', { hasText: new RegExp(`^${projectName}$`) });
  if (await listed.count()) {
    await t.click(listed.first());
  } else {
    // A closed project is not in the default project list; a person reaches it
    // through the header's Jump to a project box.
    await t.click('#project-jump .drdn-trigger');
    await p().locator('#projects-quick-search').fill(projectName);
    await t.click(p().locator('#project-jump .drdn-items a', { hasText: new RegExp(`^\\s*${projectName}\\s*$`) }).first());
  }
  await t.menu(/^Settings$|^Instellingen$/, '#main-menu');
  await t.click(p().locator('.tabs a', { hasText: /^Project-specific workflows$|^Projectspecifieke workflows$/ }).first());
}

async function editPair(role, tracker, scope = TAB) {
  await p().locator(`${scope} select[name=role_id]`).selectOption({ label: role });
  await p().locator(`${scope} select[name=tracker_id]`).selectOption({ label: tracker });
  await t.click(p().locator(`${scope} input[type=submit]`).first());
}

// Follows a link as a person does and answers the HTTP status of the page it
// opened: an error page is a page too, and the walk has to say which it got.
async function follow(loc) {
  const nav = p().waitForResponse(r => r.request().isNavigationRequest() && r.request().frame() === p().mainFrame());
  await t.click(loc);
  return (await nav).status();
}
// What the opened page is: an error is a status of 400 or more, Redmine's own
// error page (an h2 of 403, 404 or 500), or a flash error.
const pageError = async status => {
  const h2 = (await t.text('#content h2')) || '';
  const flash = await t.text('#flash_error, #errorExplanation');
  if (status >= 400 || /^(403|404|500)\b/.test(h2)) return `${status} ${h2}`;
  return flash ? `flash: ${flash}` : null;
};
// Every link of the contextual menus, followed one by one, back to the page
// that showed them after each (plugin-sessions rule of 2026-12-19). Answers
// the links that opened an error, and how many were followed.
async function followAll(only = /./) {
  const hrefs = [...new Set(await p().locator('#content .contextual a').evaluateAll(as => as.map(a => a.getAttribute('href'))))]
    .filter(href => href && only.test(href));
  const errors = [];
  for (const href of hrefs) {
    const status = await follow(p().locator(`#content .contextual a[href="${href}"]`).first());
    const error = await pageError(status);
    if (error) errors.push(`${href} -> ${error}`);
    await p().goBack();
    await t.page.waitForLoadState('load');
  }
  return { followed: hrefs.length, errors };
}
const graphLink = () => p().locator('#content .contextual a', { hasText: /^\s*Workflow diagram\s*$/ }).first();
const linkNote = async () => t.text('#content p.project-workflow-admin-link-note');

const compareLink = () => p().locator('#content .contextual a.project-workflow-compare-link, #content .contextual a',
  { hasText: /Compare with the generic workflow|Vergelijken met de algemene workflow/ }).first();

// The seed gives the generic workflow no field rule, so no field cell could
// show a generic value struck through. The administrator adds one through the
// generic matrix -- Due date required in the first status -- and takes it out
// again at the end.
async function genericDueDate(rule) {
  await t.login('admin');
  await t.clickLink('Administration', '#top-menu');
  await t.clickLink('Project workflows', '#admin-menu');
  await t.clickLink('Fields permissions', '#content .tabs');
  await p().locator('#content select[name="project_id[]"]').selectOption({ label: 'Generic' });
  await p().locator('#content select[name="role_id[]"]').selectOption({ label: 'Developer' });
  await p().locator('#content select[name="tracker_id[]"]').selectOption({ label: 'Bug' });
  await t.click(p().locator('#content input[type=submit][value="Edit"]').first());
  const row = p().locator('#workflow_form tr', { has: p().locator('td.name', { hasText: /^\s*Due date/ }) }).first();
  await row.locator('select').first().selectOption(rule);
  await t.click(p().locator('#workflow_form input[type=submit]').first());
}
await genericDueDate('required');
await t.step('P0-generic-rule', 'admin: Project workflows > Fields permissions, Generic, Developer, Bug, Edit; Due date Required in the first status; Save',
  'Successful update', { shot: false });

// ------------------------------------------------------------- manager, Beta
await t.login('wt-manager');
await openProjectTab('Beta');
await editPair('Developer', 'Bug');
await t.click(compareLink());
await t.step('C1-compare-transitions', 'wt-manager: Beta > Settings > Project-specific workflows; Developer, Bug, Edit; Compare',
  PHASE === 'before' ? 'Before the change: the list of differences' :
    'The edit screen\'s matrix, green only-Beta, red struck only-generic, grey both; legend; list folded', { extra: { matrix: await matrix() } });

if (PHASE !== 'before') {
  await t.click(p().locator('fieldset.project-workflow-comparison-list legend').first());
  await t.step('C2-list-unfolded', 'Unfold Differences as a list', 'The old list, every line with its side', {
    extra: { rows: await p().locator('fieldset.project-workflow-comparison-list table.project-workflow-comparison tbody tr').count() } });
  await t.clickLink('Open this workflow', '#content .contextual');
}

if (PHASE === 'before') await p().goBack();
await t.clickLink('Fields permissions', '#content .tabs');
await t.click(compareLink());
await t.step('C3-compare-permissions', 'Fields permissions tab, Compare',
  PHASE === 'before' ? 'Before the change: the list of differences' :
    'The field grid: Beta\'s value per cell, the generic value struck beside it, green on changed cells', { extra: { matrix: await matrix() } });

if (PHASE !== 'before') {
  // The project screens' own links, every one followed, for every role and
  // tracker the tab offers, in Beta and in the closed Zeta (plugin-sessions rule
  // of 2026-12-19). Both matrices: their headers carry Summary, Diagram and
  // Compare.
  const projectVariants = [];
  for (const project of ['Beta', 'Zeta']) {
    await openProjectTab(project);
    const roles = await p().locator(`${TAB} select[name=role_id] option`).allInnerTexts();
    const trackers = await p().locator(`${TAB} select[name=tracker_id] option`).allInnerTexts();
    for (const role of roles) {
      for (const tracker of trackers) {
        await editPair(role.trim(), tracker.trim());
        const transitions = await followAll();
        await t.clickLink(/^Fields permissions$/, '#content .tabs');
        const permissions = await followAll();
        projectVariants.push({ project, role: role.trim(), tracker: tracker.trim(), transitions, permissions });
        await openProjectTab(project);
      }
    }
  }
  await t.step('C3b-project-links', 'wt-manager: Beta and Zeta (closed) > Settings > Project-specific workflows; every role x tracker, both matrices; every contextual link followed',
    'No link opens an error page', { shot: false, extra: {
      followed: projectVariants.reduce((n, v) => n + v.transitions.followed + v.permissions.followed, 0),
      failed: projectVariants.filter(v => v.transitions.errors.length || v.permissions.errors.length), projectVariants } });

  // ----------------------------------------------------------- manager, Alpha
  await openProjectTab('Alpha');
  await editPair('Developer', 'Bug');
  await t.step('C4-alpha-inherits', 'Alpha, Developer, Bug, Edit', 'No Compare link while Alpha follows the generic workflow', {
    shot: false, extra: { contextual: await contextual() } });

  await t.click(p().locator('.project-workflow-scope a', { hasText: 'Give own workflow (copy' }).first());
  await t.click(compareLink());
  await t.step('C5-identical', 'Give own workflow (copy), Compare', 'The identical message, no matrix', { extra: { matrix: await matrix() } });

  await t.clickLink('Open this workflow', '#content .contextual');
  const grid = 'table.transitions-always tbody td input[type=checkbox]:not(:disabled)';
  // Pinned by name: a locator is lazy, and "the first unticked box" is the
  // one just unticked once it has been.
  const byName = async sel => p().locator(`input[type=checkbox][name="${await p().locator(sel).first().getAttribute('name')}"]`);
  const ticked = await byName(`${grid}:checked`);
  const unticked = await byName(`${grid}:not(:checked)`);
  const untickedTitle = await unticked.locator('xpath=..').getAttribute('title');
  const tickedTitle = await ticked.locator('xpath=..').getAttribute('title');
  await ticked.uncheck();
  await unticked.check();
  await t.click(p().locator('#workflow_form input[type=submit]').first());
  await t.click(compareLink());
  await t.step('C6-one-each', `Untick "${tickedTitle}", tick "${untickedTitle}", Save, Compare`,
    'One red struck cell and one green cell, both named in the folded list', { extra: { matrix: await matrix() } });

  // ----------------------------------------------------------- viewer
  await t.login('wt-viewer');
  await openProjectTab('Beta');
  await editPair('Developer', 'Bug');
  await t.click(compareLink());
  await t.step('C7-viewer', 'wt-viewer: Beta, Developer, Bug, Edit, Compare', 'The same read-only comparison', {
    shot: false, extra: { matrix: await matrix(), forms: await p().locator('#content form').count() } });
  const generic = await t.go('/project_workflow_rules/graph?tracker_id[]=1&role_id[]=4');
  await t.step('A8-viewer-generic-graph-url', 'wt-viewer: typed address of the generic diagram', '403', {
    shot: false, extra: { status: generic } });

  // ----------------------------------------------------------- refused
  for (const login of ['wt-reporter', 'wt-outsider']) {
    await t.login(login);
    const code = await t.go('/projects/wt-beta/workflow/compare?tracker_id=1&role_id=4&rule_type=transitions');
    await t.step(`C8-${login}`, `${login}: typed address of Beta's comparison`, '403 (or 404 for a project the outsider cannot see)', {
      shot: false, extra: { status: code } });
  }

  // ----------------------------------------------------------- Dutch
  await t.login('wt-beheerder', { lang: 'nl' });
  await openProjectTab('Alpha');
  await editPair('Developer', 'Bug');
  await t.click(compareLink());
  await t.step('C9-dutch', 'wt-beheerder (Dutch): Alpha, Developer, Bug, Bewerken, Vergelijken',
    'Dutch legend: Alleen in dit project, Alleen in de algemene workflow, In beide, In geen van beide; Verschillen als lijst', {
      extra: { matrix: await matrix(), legendFolded: await t.text('fieldset.project-workflow-comparison-list legend') } });

  // ----------------------------------------------------------- administrator
  await t.login('admin');
  await t.clickLink('Administration', '#top-menu');
  await t.clickLink(/^Workflow$/, '#admin-menu');
  await p().locator('#content select[name="role_id[]"]').selectOption({ label: 'Developer' });
  await p().locator('#content select[name="tracker_id[]"]').selectOption({ label: 'Bug' });
  await t.click(p().locator('#content input[type=submit]').first());
  await t.step('K1-core-matrix', 'Administration > Workflow (core): Developer, Bug, Edit', 'Core\'s matrix, for the look');

  const adminEdit = async (projects, roles = ['Developer'], trackers = ['Bug']) => {
    await t.clickLink('Administration', '#top-menu');
    await t.clickLink('Project workflows', '#admin-menu');
    // Several values: core's toggle beside the select first, as a person does.
    for (const [name, labels] of [['project_id[]', projects], ['role_id[]', roles], ['tracker_id[]', trackers]]) {
      const select = p().locator(`#content select[name="${name}"]`);
      if (labels.length > 1 && !(await select.evaluate(e => e.multiple))) {
        await t.click(select.locator('xpath=following-sibling::span[contains(@class,"toggle-multiselect")]').first());
      }
      await select.selectOption(labels.map(label => (typeof label === 'string' ? { label } : label)));
    }
    await t.click(p().locator('#content input[type=submit][value="Edit"]').first());
  };

  await adminEdit(['Generic']);
  await t.step('A1-generic', 'Administration > Project workflows: Generic, Developer, Bug, Edit',
    'Workflow diagram top right, no Compare', { extra: { contextual: await contextual() } });
  let status = await follow(graphLink());
  await t.step('A2-generic-diagram', 'Workflow diagram', 'Project workflows » Generic » Workflow diagram: drawing, diagnostics, table; Open this workflow', {
    extra: { status, svg: await p().locator('svg.project-workflow-graph-svg').count(), rows: await p().locator('table.project-workflow-graph-transitions tbody tr').count() } });
  await t.clickLink('Open this workflow', '#content .contextual');
  await t.step('A2b-back', 'Open this workflow', 'The generic matrix, Developer and Bug selected', { shot: false });

  await adminEdit(['Beta']);
  await t.step('A3-beta', 'Beta, Developer, Bug, Edit', 'Workflow diagram and Compare top right', { shot: false, extra: { contextual: await contextual() } });
  status = await follow(compareLink());
  await t.step('A4-beta-compare', 'Compare', 'Beta\'s comparison page', { shot: false, extra: { status, matrix: await matrix() } });
  await p().goBack();
  await t.clickLink('Fields permissions', '#content .tabs');
  status = await follow(compareLink());
  await t.step('A5-beta-permissions-compare', 'Fields permissions tab, Compare', 'Beta\'s field comparison', {
    shot: false, extra: { status, url: p().url().replace(t.BASE, ''), matrix: await matrix() } });
  await p().goBack();
  status = await follow(graphLink());
  await t.step('A5b-beta-diagram', 'Back, Workflow diagram', 'Beta\'s diagram for Developer', { shot: false, extra: { status } });

  // 2026-12-19: the selection Jan's 404 came from. Role = all names WT reviewer,
  // which has no member in Beta; WT Hub is a tracker Beta has not enabled.
  await adminEdit(['Beta'], [{ value: 'all' }]);
  await t.step('A10-all-roles', 'Beta, Role all, Bug, Edit',
    'Workflow diagram top right; a note naming the roles the diagram leaves out, WT reviewer among them', {
      extra: { contextual: await contextual(), note: await linkNote() } });
  status = await follow(graphLink());
  await t.step('A10b-all-roles-diagram', 'Workflow diagram', 'Beta\'s diagram for the roles Beta offers, HTTP 200', {
    extra: { status, roles: await p().locator('#content select[name="role_id[]"] option:checked').allInnerTexts() } });
  await adminEdit(['Beta'], ['WT reviewer']);
  await t.step('A11-role-without-members', 'Beta, WT reviewer, Bug, Edit',
    'No Workflow diagram, no Compare; a note that none of the selected roles is used in Beta', {
      extra: { contextual: await contextual(), note: await linkNote() } });
  await adminEdit(['Beta'], ['Developer'], ['WT Hub']);
  await t.step('A12-tracker-not-enabled', 'Beta, Developer, WT Hub, Edit',
    'No Workflow diagram, no Compare; a note that WT Hub is not enabled in Beta', {
      extra: { contextual: await contextual(), note: await linkNote() } });
  await adminEdit(['Generic'], [{ value: 'all' }]);
  status = await follow(graphLink());
  await t.step('A13-generic-all-roles', 'Generic, Role all, Bug, Edit, Workflow diagram', 'The generic diagram, HTTP 200', {
    shot: false, extra: { status } });

  // Every variant of the selection that can produce a Diagram or Compare link,
  // against the irregular seed data: all roles, the built-in roles, a role
  // without members, a role held only by a locked user, a tracker switched off,
  // and a closed project with its own workflow. Every link followed.
  await adminEdit(['Generic']);
  const roleOptions = await p().locator('#content select[name="role_id[]"] option').allInnerTexts();
  const variants = [];
  for (const project of ['Generic', 'Beta', 'Zeta']) {
    for (const role of ['all', 'Developer', 'Non member', 'Anonymous', 'WT reviewer', 'WT auditor']) {
      if (role !== 'all' && !roleOptions.some(o => o.trim() === role)) { variants.push({ project, role, absent: true }); continue; }
      for (const tracker of ['Bug', 'WT Hub']) {
        await adminEdit([project], [role === 'all' ? { value: 'all' } : role], [tracker]);
        for (const tab of ['Status transitions', 'Fields permissions']) {
          if (tab === 'Fields permissions') await t.clickLink(tab, '#content .tabs');
          const result = await followAll(/\/workflow\/(graph|compare)|project_workflow_rules\/graph/);
          variants.push({ project, role, tracker, tab, ...result, note: await linkNote() });
        }
      }
    }
  }
  const failed = variants.filter(v => v.errors && v.errors.length);
  await t.step('A14-every-variant', 'Generic, Beta, Zeta (closed) x all, Developer, Non member, Anonymous, WT reviewer, WT auditor (locked user only) x Bug, WT Hub x both tabs; every Diagram and Compare link followed',
    'No link opens an error page', { shot: false, extra: {
      followed: variants.reduce((n, v) => n + (v.followed || 0), 0), failed, absentRoles: variants.filter(v => v.absent).map(v => v.role), variants } });

  await adminEdit(['Alpha Sub']);
  await t.step('A6-inherits', 'Alpha Sub (follows generic), Developer, Bug, Edit', 'Workflow diagram only', {
    shot: false, extra: { contextual: await contextual() } });
  for (const [id, projects, trackers] of [['A7a', ['Alpha', 'Beta'], ['Bug']], ['A7b', ['Generic', 'Beta'], ['Bug']],
    ['A7c', ['Beta'], ['Bug', 'Feature']]]) {
    await adminEdit(projects, ['Developer'], trackers);
    await t.step(`${id}-several`, `${projects.join(' + ')}, ${trackers.join(' + ')}, Edit`, 'Neither link', {
      shot: false, extra: { contextual: await contextual() } });
  }
}

await genericDueDate('');
await t.step('P9-generic-rule-removed', 'admin: the same cell back to blank, Save', 'Successful update', { shot: false });

await t.done();
