# frozen_string_literal: true

require_relative '../spec_helper'

# Who opens Project -> Settings through this plugin, in an open and in a closed
# project: exactly who sees its tab there. Until 2026-12-24 both permissions
# mapped projects#settings; Redmine asks per action whether a closed project
# allows it, so the read permission opened a Settings page without a tab for
# every role that may edit the project.
describe 'access to the project settings page', type: :request do
  fixtures :projects, :roles, :trackers, :issue_statuses, :users, :email_addresses,
           :members, :member_roles, :enabled_modules, :projects_trackers

  let(:project) { projects(:projects_001) }

  # jsmith, with one role that holds these permissions and nothing else.
  def log_in_with(*permissions)
    role = Role.create!(name: 'Settings visitor', permissions: permissions)
    Member.find_by!(project_id: project.id, user_id: 2).update!(role_ids: [role.id])
    post signin_path, params: { username: 'jsmith', password: 'jsmith' }
  end

  def settings_tabs
    get settings_project_path(project)
    return response.status unless response.successful?

    Nokogiri::HTML(response.body).css('#content div.tabs a[id^="tab-"]').map { |a| a['id'].delete_prefix('tab-') }.uniq
  end

  def settings_in_menu?
    get project_path(project)
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML(response.body).css('#main-menu a.settings').any?
  end

  %i[view_project_workflow_rules manage_project_workflow_rules].each do |permission|
    it "opens on the workflow tab for a role holding #{permission} only, the project open or closed" do
      log_in_with(permission)

      expect(settings_tabs).to include('project_workflows')
      expect(settings_in_menu?).to be(true)

      project.close

      expect(settings_tabs).to include('project_workflows')
      expect(settings_in_menu?).to be(true)
    end
  end

  it 'stays shut in a closed project for a role that may edit the project and sees no tab' do
    log_in_with(:edit_project, :manage_members, :manage_versions)
    expect(settings_tabs).to include('info')

    project.close

    expect(settings_in_menu?).to be(false)
    expect(settings_tabs).to eq(403)
  end

  it 'stays shut with the issue tracking module off, whatever the role holds of this plugin' do
    project.disable_module!(:issue_tracking)
    log_in_with(:view_project_workflow_rules, :manage_project_workflow_rules)

    expect(settings_in_menu?).to be(false)
    expect(settings_tabs).to eq(403)
  end

  it 'passes the caller\'s own condition on to the check of the tab' do
    log_in_with(:view_project_workflow_rules)
    settings = { controller: 'projects', action: 'settings' }

    expect(User.find(2).allowed_to?(settings, project) { true }).to be(true)
    expect(User.find(2).allowed_to?(settings, project) { false }).to be(false)
  end
end
