# frozen_string_literal: true

# Synthetic data for the UX walkthrough (test/walkthrough/README.md). Run with
# `bundle exec rails runner plugins/redmine_project_workflows/test/walkthrough/seed.rb`
# on a Redmine whose default data (`rake redmine:load_default_data`) is loaded.
#
# Idempotent, and it resets: every run puts the walkthrough projects back in
# their starting state, so the walk can be repeated after a fix. It only touches
# what it created (users wt-*, projects wt-*, roles "WT ...", custom fields "WT ...").
#
# Users (password WT_PASSWORD, default Walkthrough1!):
#   admin        administrator (password reset to the same)
#   wt-manager   Manager + "WT workflow manager" in Alpha, Alpha Sub, Beta
#   wt-viewer    "WT workflow viewer" (view_project_workflow_rules only) in Alpha and Beta
#   wt-dev       Developer in Alpha, Alpha Sub, Beta
#   wt-dual      Developer and Reporter in Alpha and Beta
#   wt-reporter  Reporter in Alpha and Beta, no plugin permission
#   wt-outsider  no membership
#   wt-beheerder Manager + "WT workflow manager" in Alpha, language Dutch
#
# Projects: Alpha (wt-alpha) with subproject Alpha Sub (wt-alpha-sub), Beta (wt-beta),
# Gamma (wt-gamma, issue tracking off). Beta starts with an own workflow for
# Bug x Developer (restricted transitions and field permissions) and an own empty
# transitions workflow for Feature x Developer. Alpha starts on the generic workflow.

# It resets the passwords of `admin` and every wt-* user to a value published
# in this repository, so it runs in development only.
unless Rails.env.development?
  abort "seed.rb: refusing to run in the #{Rails.env} environment. It resets the password of " \
        'the admin user and of every wt-* user to a published value; run it on a development ' \
        'database only (RAILS_ENV=development).'
end

password = ENV.fetch('WT_PASSWORD', 'Walkthrough1!')
PW = RedmineProjectWorkflows::Services

def wt_user(login, firstname, password, admin: false, language: 'en', lastname: 'Walk')
  user = User.find_by(login: login) ||
         User.new(login: login, firstname: firstname, lastname: lastname, mail: "#{login}@example.net")
  user.admin = admin
  user.language = language
  user.password = user.password_confirmation = password
  user.must_change_passwd = false
  user.status = User::STATUS_ACTIVE
  user.save!(validate: false)
  user
end

admin = wt_user('admin', 'Redmine', password, admin: true, lastname: 'Admin')
User.current = admin

manager_role = Role.find_by!(name: 'Manager')
developer = Role.find_by!(name: 'Developer')
reporter = Role.find_by!(name: 'Reporter')

def wt_role(name, base, extra)
  role = Role.find_by(name: name) || Role.new(name: name, assignable: true)
  role.permissions = (base.permissions + extra).uniq
  role.issues_visibility = 'all'
  role.save!
  # Reset to a copy of the base role's generic workflow on every run: walk 4
  # copies onto the generic workflow of "WT workflow viewer".
  WorkflowRule.where(role_id: role.id, project_id: nil).delete_all
  WorkflowRule.copy(nil, base, nil, role)
  role
end

wf_manager = wt_role('WT workflow manager', developer, %i[view_project_workflow_rules manage_project_workflow_rules])
wf_viewer = wt_role('WT workflow viewer', reporter, %i[view_project_workflow_rules])
# Walk 9: a role that takes part in a workflow and is nobody's in any walkthrough
# project, so Role = all on the administration screen names a role the project
# does not offer -- the selection that linked a 404 on 2026-12-19.
wt_role('WT reviewer', developer, [])
# And the irregular data a real installation has (plugin-sessions rule of
# 2026-12-19): a role held in Beta only by a locked user, and the built-in roles
# selectable on the administration screen. Anonymous gets add_issues so that it
# takes part in a workflow, as on installations that let visitors report; the
# walkthrough projects are private, so nothing becomes visible by it.
wf_auditor = wt_role('WT auditor', developer, [])
anonymous_role = Role.anonymous
anonymous_role.add_permission!(:add_issues) unless anonymous_role.permissions.include?(:add_issues)
# On the combined installation redmine_view_issue_description puts opening an
# issue behind a permission of its own; grant it where it exists, as production
# roles have it.
neighbour_permissions = %i[view_issue_description].select { |n| Redmine::AccessControl.permission(n) }
[manager_role, developer, reporter, wf_manager, wf_viewer].each do |r|
  r.permissions = (r.permissions + neighbour_permissions).uniq
  r.permissions -= %i[view_project_workflow_rules manage_project_workflow_rules] unless r.name.start_with?('WT ')
  r.save!
end

users = {
  manager: wt_user('wt-manager', 'Maria', password),
  viewer: wt_user('wt-viewer', 'Victor', password),
  dev: wt_user('wt-dev', 'Dana', password),
  dual: wt_user('wt-dual', 'Duo', password),
  reporter: wt_user('wt-reporter', 'Rita', password),
  outsider: wt_user('wt-outsider', 'Otto', password),
  beheerder: wt_user('wt-beheerder', 'Bert', password, language: 'nl'),
  locked: wt_user('wt-locked', 'Lou', password)
}

trackers = Tracker.where.not(name: 'WT Hub').sorted.to_a
bug, feature, support = %w[Bug Feature Support].map { |n| Tracker.find_by!(name: n) }
status = IssueStatus.all.index_by(&:name)
core_statuses = IssueStatus.where(name: ['New', 'In Progress', 'Resolved', 'Feedback', 'Closed', 'Rejected'])

# Walk 7: a hub-shaped workflow, in a project and tracker of its own so that the
# other walks do not see it. Synthetic status names: Active is the hub, six side
# statuses go out of it and back, each side status can close, and Closed can be
# reopened.
hub_names = ['In Review', 'Active', 'Assigned', 'Reopened'] + (1..6).map { |i| "Side #{i}" }
hub_names.each { |name| status[name] ||= IssueStatus.create!(name: name, is_closed: false) }
hub = Tracker.find_by(name: 'WT Hub') ||
      Tracker.create!(name: 'WT Hub', default_status: status['New'], is_in_roadmap: false)

def wt_cf(klass, name, attrs)
  cf = klass.find_by(name: name) || klass.new(name: name)
  cf.assign_attributes(attrs)
  cf.save!
  cf
end
customer_ref = wt_cf(IssueCustomField, 'WT Customer ref', field_format: 'string', is_for_all: true,
                                                         trackers: trackers, visible: true)
wt_cf(IssueCustomField, 'WT Severity', field_format: 'list', possible_values: %w[Low High],
                                                 is_for_all: true, trackers: [bug], visible: true)

modules = %w[issue_tracking time_tracking wiki]
def wt_project(identifier, name, modules, parent: nil, trackers: Tracker.where.not(name: 'WT Hub').sorted.to_a)
  project = Project.find_by(identifier: identifier) || Project.new(identifier: identifier, name: name)
  project.name = name
  project.description = "#{name}, synthetic project for the workflow walkthrough."
  project.is_public = false
  project.status = Project::STATUS_ACTIVE
  project.enabled_module_names = modules
  project.trackers = trackers
  project.save!
  project.set_parent!(parent) if parent && project.parent_id != parent.id
  project
end

alpha = wt_project('wt-alpha', 'Alpha', modules)
alpha_sub = wt_project('wt-alpha-sub', 'Alpha Sub', modules, parent: alpha)
beta = wt_project('wt-beta', 'Beta', modules)
gamma = wt_project('wt-gamma', 'Gamma', %w[wiki])
delta = wt_project('wt-delta', 'Delta', modules, trackers: [hub])
# Closed after its own workflow is seeded, below: read-only, still selectable.
zeta = wt_project('wt-zeta', 'Zeta', modules)
wt_projects = [alpha, alpha_sub, beta, gamma, delta, zeta]

memberships = {
  alpha => { manager: [manager_role, wf_manager], viewer: [wf_viewer], dev: [developer], dual: [developer, reporter],
             reporter: [reporter], beheerder: [manager_role, wf_manager] },
  alpha_sub => { manager: [manager_role, wf_manager], dev: [developer] },
  beta => { manager: [manager_role, wf_manager], viewer: [wf_viewer], dev: [developer], dual: [developer, reporter],
            reporter: [reporter], locked: [wf_auditor] },
  gamma => { manager: [manager_role, wf_manager] },
  delta => { manager: [manager_role, wf_manager], dev: [developer] },
  zeta => { manager: [manager_role, wf_manager], dev: [developer] }
}
wt_projects.each { |p| Member.where(project_id: p.id).destroy_all }
memberships.each do |project, by_user|
  by_user.each { |key, roles| Member.create!(principal: users[key], project: project, roles: roles) }
end

users[:locked].lock!

# Walk 6 sets generic Impact/Urgency rules for Developer (redmine_itil_priority);
# remove them so every run starts from the same generic workflow.
WorkflowPermission.where(project_id: nil, role_id: developer.id, field_name: %w[impact_id urgency_id]).delete_all

# Reset every project decision on the walkthrough projects, then seed Beta's.
ids = wt_projects.map(&:id)
ProjectWorkflowScope.where(project_id: ids).delete_all
WorkflowRule.where(project_id: ids).delete_all
PW::Resolver.reset_cache! if PW::Resolver.respond_to?(:reset_cache!)

PW::ScopeWriter.enable(project_ids: [beta.id], tracker_ids: [bug.id], role_ids: [developer.id],
                       rule_type: ProjectWorkflowScope::TRANSITIONS, copy_generic: false, user: admin)
t = ->(pairs) { pairs.to_h { |from, tos| [from.to_s, tos.to_h { |to| [to.to_s, { 'always' => '1' }] }] } }
PW::TransitionWriter.replace_transitions(
  beta, [bug], [developer],
  t.call({ 0 => [status['New'].id],
           status['New'].id => [status['In Progress'].id],
           status['In Progress'].id => [status['Resolved'].id, status['Feedback'].id],
           status['Feedback'].id => [status['In Progress'].id] })
)
PW::ScopeWriter.enable(project_ids: [beta.id], tracker_ids: [bug.id], role_ids: [developer.id],
                       rule_type: ProjectWorkflowScope::PERMISSIONS, copy_generic: false, user: admin)
PW::PermissionWriter.replace_permissions(
  beta, [bug], [developer],
  core_statuses.to_h do |s|
    [s.id.to_s, { 'due_date' => 'readonly', customer_ref.id.to_s => (s.name == 'In Progress' ? 'required' : '') }]
  end
)
PW::ScopeWriter.enable(project_ids: [beta.id], tracker_ids: [feature.id], role_ids: [developer.id],
                       rule_type: ProjectWorkflowScope::TRANSITIONS, copy_generic: false, user: admin)

PW::ScopeWriter.enable(project_ids: [zeta.id], tracker_ids: [bug.id], role_ids: [developer.id],
                       rule_type: ProjectWorkflowScope::TRANSITIONS, copy_generic: true, user: admin)
zeta.close

sides = (1..6).map { |i| status["Side #{i}"].id }
active, closed, reopened, assigned = status.values_at('Active', 'Closed', 'Reopened', 'Assigned').map(&:id)
PW::ScopeWriter.enable(project_ids: [delta.id], tracker_ids: [hub.id], role_ids: [developer.id],
                       rule_type: ProjectWorkflowScope::TRANSITIONS, copy_generic: false, user: admin)
PW::TransitionWriter.replace_transitions(
  delta, [hub], [developer],
  t.call({ 0 => [status['New'].id],
           status['New'].id => [status['In Review'].id, active],
           status['In Review'].id => [active, sides[0], sides[1]],
           active => sides + [assigned, closed],
           assigned => [active, closed],
           closed => [reopened],
           reopened => [closed, active] }.merge(sides.to_h { |side| [side, [active, closed]] }))
)

# Issues: several trackers and statuses, some assigned.
Issue.where(project_id: ids).order(id: :desc).each(&:destroy)
def wt_issue(project, tracker, subject, status, author, assigned_to: nil)
  issue = Issue.new(project: project, tracker: tracker, subject: subject, author: author,
                    priority: IssuePriority.default || IssuePriority.first, assigned_to: assigned_to)
  issue.status = tracker.default_status
  issue.save!
  # Straight to the status, past the workflow: this is the starting data the walk checks the workflow against.
  Issue.where(id: issue.id).update_all(status_id: status.id) if status != issue.status # rubocop:disable Rails/SkipsModelValidations
  issue.reload
end
[[alpha, bug, 'Alpha login fails', 'New', :dev],
 [alpha, bug, 'Alpha report export slow', 'In Progress', :dev],
 [alpha, bug, 'Alpha typo on start page', 'Resolved', nil],
 [alpha, feature, 'Alpha dark mode', 'New', nil],
 [alpha, support, 'Alpha password reset request', 'Feedback', :dual],
 [alpha, bug, 'Alpha crash closed', 'Closed', nil],
 [alpha_sub, bug, 'Alpha Sub sync error', 'New', :dev],
 [beta, bug, 'Beta upload rejected', 'New', :dev],
 [beta, bug, 'Beta timeout in search', 'In Progress', :dev],
 [beta, feature, 'Beta CSV import', 'New', :dev],
 [beta, support, 'Beta access request', 'New', :dev]].each do |project, tracker, subject, st, assignee|
  wt_issue(project, tracker, subject, status.fetch(st), users[:reporter],
           assigned_to: assignee && users[assignee])
end

Setting.default_language = 'en'
puts "Seeded: #{wt_projects.size} projects, #{Issue.where(project_id: ids).count} issues, " \
     "#{ProjectWorkflowScope.where(project_id: ids).count} scopes, " \
     "#{WorkflowRule.where(project_id: ids).count} project rules"
