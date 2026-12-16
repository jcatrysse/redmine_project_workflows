// Walk 3: the effect. As each role, open, edit and bulk-edit issues and use the
// issue list context menu, and compare what the issue form offers with what the
// workflow screens promise. Run after seed.rb (Beta's workflow) and, for the
// Alpha checks, after 02_project.mjs (Alpha's workflow made through the UI).
//
// Every comparison is recorded as a check with `ok` true or false, so a rerun
// after a fix shows the difference without reading screenshots.
import fs from 'node:fs';
import { walk } from './lib.mjs';

const t = await walk('effect');
const p = () => t.page;
const checks = [];
function check(id, what, expected, actual) {
  const norm = v => JSON.stringify(Array.isArray(v) ? [...v].sort() : v);
  const ok = norm(expected) === norm(actual);
  checks.push({ id, what, expected, actual, ok });
  t.note(id, `${ok ? 'OK  ' : 'FAIL'} ${what}: expected ${norm(expected)}, got ${norm(actual)}`);
}

async function openProjectIssues(projectName) {
  await t.menu(/^Projects$|^Projecten$/, '#top-menu');
  await t.clickLink(new RegExp(`^${projectName}$`), '#content');
  await t.menu(/^Issues$|^Issues$|^Problemen$/, '#main-menu');
}
async function openIssue(projectName, subject) {
  await openProjectIssues(projectName);
  await t.clickLink(subject, 'table.issues');
}
async function editForm() {
  await t.click(p().locator('#content .contextual a', { hasText: /^Edit$|^Bewerken$/ }).first());
}
const statusOptions = async () => {
  const sel = p().locator('select#issue_status_id');
  if (!(await sel.count())) return { select: false, text: await t.text('#all_attributes p:has(label[for=issue_status_id]), #all_attributes .status') };
  return { select: true, options: (await sel.locator('option').allInnerTexts()).map(s => s.trim()) };
};
const fieldState = async (id) => {
  const input = p().locator(`#issue_${id}`);
  const present = (await input.count()) > 0;
  const label = p().locator(`label[for=issue_${id}]`).first();
  const required = (await label.count()) ? (await label.locator('.required').count()) > 0 : false;
  return { present, required };
};
async function customFieldId() {
  const lab = p().locator('label', { hasText: 'WT Customer ref' }).first();
  if (!(await lab.count())) return null;
  return (await lab.getAttribute('for'));
}
async function panel() {
  const link = p().locator('a.project-workflow-map-link').first();
  if (!(await link.count())) return null;
  await t.click(link);
  await p().locator('#ajax-modal .project-workflow-map').waitFor({ timeout: 5000 }).catch(() => {});
  const rows = await p().locator('#ajax-modal table.project-workflow-map-transitions tbody tr').evaluateAll(trs =>
    trs.map(tr => [...tr.querySelectorAll('td')].map(td => td.textContent.replace(/\s+/g, ' ').trim())));
  const scope = await p().locator('#ajax-modal .project-workflow-map-scopes').innerText().catch(() => '');
  return { rows, scope: scope.replace(/\s+/g, ' ') };
}
async function closePanel() {
  const close = p().locator('.ui-dialog-titlebar-close').first();
  if (await close.isVisible().catch(() => false)) await t.click(close);
  if (await p().locator('.ui-widget-overlay').isVisible().catch(() => false)) await p().keyboard.press('Escape');
}

// ---------------------------------------------------------------- developer, Beta (seeded own workflow)
await t.login('wt-dev');
await openIssue('Beta', 'Beta upload rejected');
await editForm();
let s = await statusOptions();
await t.step('E01-dev-beta-new', 'wt-dev edits "Beta upload rejected" (Bug, New) in Beta', 'Status: New, In Progress only; Due date read-only');
check('E01-status', 'Beta Bug New, Developer: statuses offered', ['New', 'In Progress'], s.options || s.text);
check('E01-due', 'Due date read-only (no input)', false, (await fieldState('due_date')).present);
const cf = await customFieldId();
t.note('E01-cf', `WT Customer ref field id: ${cf}`);

const pn = await panel();
await t.step('E02-panel', 'Open "Workflow for this issue" next to Status', 'Own workflow; New -> In Progress, available');
t.note('E02-panel-rows', JSON.stringify(pn));
check('E02-panel-targets', 'Panel lists exactly the offered targets', ['In Progress'], (pn?.rows || []).map(r => r[0]));
await closePanel();

// Status change to In Progress: Customer ref becomes required.
await p().selectOption('select#issue_status_id', { label: 'In Progress' });
await p().waitForLoadState('networkidle').catch(() => {});
await p().waitForTimeout(800);
const cfReq = cf ? (await p().locator(`label[for=${cf}] .required`).count()) > 0 : null;
check('E03-cf-required', 'WT Customer ref required after choosing In Progress', true, cfReq);
await t.click(p().locator('#issue-form input[type=submit][name=commit], #issue-form input[type=submit]').first());
await t.step('E03-save-without-cf', 'Choose In Progress and submit without WT Customer ref', 'Refused: WT Customer ref cannot be blank; input kept');

await openIssue('Beta', 'Beta timeout in search');
await editForm();
s = await statusOptions();
await t.step('E04-dev-beta-inprogress', 'wt-dev edits "Beta timeout in search" (Bug, In Progress)', 'In Progress, Resolved, Feedback');
check('E04-status', 'Beta Bug In Progress, Developer', ['In Progress', 'Resolved', 'Feedback'], s.options || s.text);

// Tracker change on an existing issue: Support -> Bug.
await openIssue('Beta', 'Beta access request');
await editForm();
s = await statusOptions();
t.note('E05-support-options', JSON.stringify(s));
await p().selectOption('select#issue_tracker_id', { label: 'Bug' });
await p().waitForLoadState('networkidle').catch(() => {});
await p().waitForTimeout(800);
s = await statusOptions();
await t.step('E05-tracker-change', 'Change tracker Support -> Bug on "Beta access request"', 'Statuses follow Beta Bug x Developer: New, In Progress');
check('E05-status', 'After tracker change to Bug', ['New', 'In Progress'], s.options || s.text);
check('E05-due', 'Due date read-only after tracker change', false, (await fieldState('due_date')).present);

// New issue.
await openProjectIssues('Beta');
await t.click('#main-menu a.new-object');
await t.click(p().locator('a.new-issue-sub').first());
await p().selectOption('select#issue_tracker_id', { label: 'Bug' }).catch(() => {});
await p().waitForTimeout(800);
s = await statusOptions();
await t.step('E06-new-issue', 'New issue in Beta, tracker Bug', 'Status New only (the own New issue rule)');
check('E06-status', 'New Bug in Beta, Developer', ['New'], s.options || s.text);

// Context menu and bulk edit on the issue list.
await openProjectIssues('Beta');
const rowOf = subject => p().locator('table.issues tr.issue', { hasText: subject }).first();
await rowOf('Beta upload rejected').locator('td.status').click({ button: 'right' });
await p().locator('#context-menu').waitFor({ timeout: 5000 }).catch(() => {});
const statusFolder = () => p().locator('#context-menu li.folder').filter({ has: p().locator('a.submenu', { hasText: /^Status$/ }) }).first();
await statusFolder().hover().catch(() => {});
const cmStatus = async () => statusFolder()
  .locator('ul a').evaluateAll(as => as.map(a => (a.classList.contains('disabled') ? '(disabled) ' : '') + a.textContent.trim()));
let cm = await cmStatus();
await t.step('E07-context-menu', 'Right-click "Beta upload rejected", hover Status', 'In Progress only (and current status shown as such)', { fullPage: false });
check('E07-cm', 'Context menu statuses, one New Bug', ['In Progress'], cm.filter(x => !x.startsWith('(disabled)')).filter(x => x !== 'New'));
t.note('E07-cm-raw', JSON.stringify(cm));
await p().keyboard.press('Escape');
await p().mouse.click(5, 5);

// Two issues: New and In Progress.
await rowOf('Beta upload rejected').locator('input[type=checkbox]').check();
await rowOf('Beta timeout in search').locator('input[type=checkbox]').check();
await rowOf('Beta timeout in search').locator('td.status').click({ button: 'right' });
await p().locator('#context-menu').waitFor({ timeout: 5000 }).catch(() => {});
await statusFolder().hover().catch(() => {});
cm = await cmStatus();
t.note('E08-cm-two', JSON.stringify(cm));
await t.step('E08-context-menu-two', 'Select the New and the In Progress Bug, right-click, Status', 'Only statuses both may move to', { fullPage: false });
const due = p().locator('#context-menu a.submenu', { hasText: /Due date/ });
t.note('E08-cm-due', `due date folder in context menu: ${await due.count()}`);
await t.click(p().locator('#context-menu a', { hasText: /^Bulk edit$|^Edit$/ }).first());
s = await statusOptions();
await t.step('E09-bulk-edit', 'Bulk edit from the context menu', 'Status choices allowed for both; no Due date field');
t.note('E09-bulk-status', JSON.stringify(s));
check('E09-due', 'Bulk edit offers no Due date (read-only for Developer)', false, (await fieldState('due_date')).present);

// ---------------------------------------------------------------- two roles: Developer (own) + Reporter (generic)
await t.login('wt-dual');
await openIssue('Beta', 'Beta upload rejected');
await editForm();
s = await statusOptions();
await t.step('E10-dual', 'wt-dual (Developer + Reporter) edits "Beta upload rejected"', 'Union: own Developer + generic Reporter');
t.note('E10-dual-status', JSON.stringify(s));
t.note('E10-dual-due', JSON.stringify(await fieldState('due_date')));
const dp = await panel();
await t.step('E11-dual-panel', 'Open the panel as wt-dual', 'One line per role, union explained');
t.note('E11-dual-panel', JSON.stringify(dp));
check('E11-panel-vs-select', 'Panel targets equal the status list (minus current)',
  (s.options || []).filter(x => x !== 'New'), (dp?.rows || []).filter(r => !/not offered|niet/i.test(r[r.length - 1])).map(r => r[0]));
await closePanel();

// ---------------------------------------------------------------- developer: own empty Feature workflow
await t.login('wt-dev');
await openIssue('Beta', 'Beta CSV import');
await editForm();
s = await statusOptions();
await t.step('E12-own-empty', 'wt-dev edits "Beta CSV import" (Feature; own empty workflow for Developer)', 'Status as plain text, panel link next to it');
check('E12-status', 'Own empty workflow: no status select', false, s.select);
const rp = await panel();
await t.step('E13-own-empty-panel', 'Open the panel next to the plain-text status', 'Explains own empty workflow');
check('E13-panel-link', 'Panel link present where the status list is not', true, rp !== null);
t.note('E13-panel', JSON.stringify(rp));
await closePanel();

// ---------------------------------------------------------------- Alpha (made through the UI in walk 2)
await t.login('wt-dev');
await openIssue('Alpha', 'Alpha login fails');
await editForm();
s = await statusOptions();
await t.step('E14-alpha-dev', 'wt-dev edits "Alpha login fails" (Bug, New)', 'Resolved no longer offered; Due date read-only; Customer ref required');
check('E14-status', 'Alpha Bug New, Developer after walk 2', ['New', 'In Progress', 'Feedback', 'Closed'], s.options || s.text);
check('E14-due', 'Due date read-only', false, (await fieldState('due_date')).present);
const cfa = await customFieldId();
check('E14-cf', 'WT Customer ref required in New', true, cfa ? (await p().locator(`label[for=${cfa}] .required`).count()) > 0 : null);
await t.click(p().locator('#issue-form input[type=submit]').first());
await t.step('E15-alpha-submit', 'Submit the unchanged issue', 'Refused while WT Customer ref is empty: an existing issue is now blocked');

await openIssue('Alpha Sub', 'Alpha Sub sync error');
await editForm();
s = await statusOptions();
await t.step('E16-alpha-sub', 'wt-dev edits "Alpha Sub sync error" (subproject)', 'Generic: Resolved offered, Due date editable');
check('E16-status', 'Subproject follows generic', ['New', 'In Progress', 'Resolved', 'Feedback', 'Closed'], s.options || s.text);
check('E16-due', 'Due date editable in subproject', true, (await fieldState('due_date')).present);

// ---------------------------------------------------------------- role change on an existing member
await t.login('wt-manager');
await t.menu(/^Projects$/, '#top-menu');
await t.clickLink(/^Beta$/, '#content');
await t.menu(/^Settings$/, '#main-menu');
await t.clickLink('Members', '.tabs');
const devRow = p().locator('#tab-content-members tr', { hasText: 'Dana Walk' }).first();
await t.click(devRow.locator('a', { hasText: 'Edit' }));
await devRow.locator('input[type=checkbox]', { hasText: '' }).first().waitFor().catch(() => {});
await devRow.locator('label', { hasText: 'Developer' }).locator('input').uncheck();
await devRow.locator('label', { hasText: 'WT workflow manager' }).locator('input').check();
await t.click(devRow.locator('input[type=submit]'));
await t.step('E17-role-change', 'wt-manager changes Dana (wt-dev) from Developer to WT workflow manager in Beta', 'Member saved');
await t.login('wt-dev');
await openIssue('Beta', 'Beta upload rejected');
await editForm();
s = await statusOptions();
await t.step('E18-after-role-change', 'wt-dev opens the same issue as WT workflow manager', 'Generic rules of that role now; Due date editable');
check('E18-status', 'Generic WT workflow manager (copy of Developer) from New', ['New', 'In Progress', 'Resolved', 'Feedback', 'Closed'], s.options || s.text);
check('E18-due', 'Due date editable after the role change', true, (await fieldState('due_date')).present);

// ---------------------------------------------------------------- Dutch panel
await t.login('wt-beheerder');
await openIssue('Alpha', 'Alpha login fails');
await editForm();
await panel();
await t.step('E19-nl-panel', 'wt-beheerder (Dutch) opens the panel on an Alpha issue', 'Panel in Dutch');

t.note('CHECKS', `${checks.filter(c => c.ok).length}/${checks.filter(c => c.expected !== null).length} ok`);
await t.done();
fs.writeFileSync(`${process.env.WT_OUT || 'docs/audit/ux-2026-12-16'}/effect-checks-${t.INSTALL}-${t.BROWSER}-${t.WIDTH}.json`, JSON.stringify(checks, null, 2));
