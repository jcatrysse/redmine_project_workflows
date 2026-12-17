// Exercises the copy screen's confirmation in
// app/views/project_workflow_rules/_copy_script.html.erb (UX-09).
//
// The suite pins the rule on the server (spec/services/generic_followers_spec.rb)
// and the markup the script reads (spec/views/project_workflow_rules/screens_spec.rb);
// this runs the script itself against a hand-built form.
//
//   node dev/check-copy-js.mjs
//
// CI runs it beside dev/check-bulk-js.mjs.
import { readFileSync } from 'node:fs';

const partial = new URL('../app/views/project_workflow_rules/_copy_script.html.erb', import.meta.url);
const block = readFileSync(partial, 'utf8').match(/<%= javascript_tag do %>([\s\S]*?)\n<% end %>/);
if (!block) {
  console.error('FAIL: could not find the javascript_tag block in the partial');
  process.exit(1);
}

let asked = [];
let answer = true;
globalThis.window = { confirm(text) { asked.push(text); return answer; } };
// eslint-disable-next-line no-new-func
const [followers, confirmCopy] = new Function(
  `${block[1]}\nreturn [projectWorkflowCopyFollowers, projectWorkflowConfirmCopy];`
)();

let failures = 0;
function check(what, got, want) {
  const ok = JSON.stringify(got) === JSON.stringify(want);
  if (!ok) { failures += 1; }
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}${ok ? '' : ` -- got ${JSON.stringify(got)}, want ${JSON.stringify(want)}`}`);
}

// Tracker 1 is enabled in projects 10, 11 and 12; tracker 2 in 11 only.
// Project 10 answers for itself for tracker 1 and role 3 (both kinds of rule).
const data = { trackers: { 1: [10, 11, 12], 2: [11] }, own: [[10, 1, 3]] };

check('every project with the tracker follows when nobody owns it', followers(data, ['2'], [3]), 1);
check('a project owning the only chosen pair does not follow', followers(data, ['1'], [3]), 2);
check('a project owning one chosen role still follows for the other', followers(data, ['1'], [3, 4]), 3);
check('a project counts once over several trackers', followers(data, ['1', '2'], [3]), 2);
check('no tracker chosen means nobody follows', followers(data, [], [3]), 0);
check('an empty list from the server means nobody follows', followers({}, ['1'], [3]), 0);

function select(id, values) {
  return { id, options: values.map(([value, selected]) => ({ value, selected })) };
}
function form(targets) {
  const controls = {
    '#project_id_target': select('project_id_target', targets),
    '#target_tracker_ids': select('target_tracker_ids', [['1', true], ['2', false]]),
    '#target_role_ids': select('target_role_ids', [['3', true], ['4', true]])
  };
  const attributes = {
    'data-project-workflow-followers': JSON.stringify(data),
    'data-project-workflow-copy-confirm': 'Follow it: %{count}. Copy?'
  };
  return { querySelector: (s) => controls[s], getAttribute: (n) => attributes[n] };
}

asked = [];
check('a copy into a project alone does not ask', confirmCopy(form([['', false], ['global', false], ['10', true]])), true);
check('...and shows no dialog', asked, []);

asked = [];
check('a copy into the generic workflow asks', confirmCopy(form([['global', true], ['10', false]])), true);
check('...naming the projects that follow it', asked, ['Follow it: 3. Copy?']);

asked = [];
answer = false;
check('cancelling the dialog stops the copy', confirmCopy(form([['global', true], ['11', true]])), false);

if (failures) {
  console.error(`\n${failures} check(s) failed`);
  process.exit(1);
}
console.log('\ncopy confirmation script OK');
