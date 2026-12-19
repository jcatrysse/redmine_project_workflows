# frozen_string_literal: true

require_relative '../spec_helper'

# The Diagram and Compare links of Administration -> Project workflows, followed
# the way a browser follows them. The administration screen selects from every
# role and tracker of the installation; the project screens it links to accept
# only what that project offers and answer 404 for anything else (F05). On
# 2026-12-19 Role = "all" with one project linked a diagram naming roles that
# project has no member for, and the link answered 404. A controller spec of
# either side alone passed: this one renders the link and requests it.
describe 'the administration links into a project', type: :request do
  fixtures :projects, :roles, :trackers, :issue_statuses, :users, :email_addresses,
           :members, :member_roles, :enabled_modules, :projects_trackers

  let(:project) { projects(:projects_001) }
  let(:tracker) { trackers(:trackers_001) }
  let(:manager) { roles(:roles_001) }
  let(:developer) { roles(:roles_002) }
  # A role that takes part in a workflow and has no member in the project.
  let!(:memberless) do
    Role.create!(name: 'Memberless reviewer', permissions: %i[view_issues edit_issues])
  end
  # A tracker the installation has and the project has not enabled.
  let!(:unused_tracker) do
    Tracker.create!(name: 'Unused here', default_status: issue_statuses(:issue_statuses_001))
  end

  before do
    RedmineProjectWorkflows::Services::Resolver.reset_cache!
    post signin_path, params: { username: 'admin', password: 'admin' }
  end

  after { Setting.clear_cache }

  def admin_matrix(rule_type: 'edit', projects: [project.id], roles: ['all'], trackers: [tracker.id])
    get "/project_workflow_rules/#{rule_type}",
        params: { project_id: projects.map(&:to_s), role_id: roles.map(&:to_s), tracker_id: trackers.map(&:to_s) }
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML(response.body)
  end

  def link(page, pattern)
    page.css('#content div.contextual a').map { |a| a['href'] }.grep(pattern)
  end

  def note(page)
    page.css('#content p.project-workflow-admin-link-note').map { |p| p.text.squish }.join(' ')
  end

  def follow(href)
    get href
    response
  end

  def own_workflow(role, rule_type = ProjectWorkflowScope::TRANSITIONS)
    give_own_workflow(project, tracker, role, rule_type)
  end

  describe 'Role = all, one project, one tracker' do
    it 'links a diagram of the roles the project offers, and the diagram answers 200' do
      page = admin_matrix
      hrefs = link(page, %r{/workflow/graph})

      expect(hrefs.size).to eq(1)
      expect(follow(hrefs.first)).to have_http_status(:ok)
      drawn = Rack::Utils.parse_nested_query(URI(hrefs.first).query)['role_id']
      expect(drawn).to contain_exactly(manager.id.to_s, developer.id.to_s)
    end

    it 'says which selected roles the diagram leaves out, and why' do
      left_out = Role.sorted.select(&:consider_workflow?) - [manager, developer]

      expect(note(admin_matrix)).to eq(
        I18n.t(:text_project_workflow_admin_links_roles_left_out, project: project.name,
                                                                  roles: left_out.map(&:name).to_sentence)
      )
      expect(left_out).to include(memberless)
    end
  end

  it 'offers no diagram, and says why, when none of the selected roles is used in the project' do
    page = admin_matrix(roles: [memberless.id])

    expect(link(page, %r{/workflow/graph})).to be_empty
    expect(note(page)).to eq(I18n.t(:text_project_workflow_admin_links_no_roles, project: project.name))
  end

  it 'offers neither link, and says why, for a tracker the project has not enabled' do
    own_workflow(developer)
    give_own_workflow(project, unused_tracker, developer)

    page = admin_matrix(roles: [developer.id], trackers: [unused_tracker.id])

    expect(link(page, %r{/workflow/(graph|compare)})).to be_empty
    expect(note(page)).to eq(I18n.t(:text_project_workflow_admin_links_tracker_not_enabled,
                                    project: project.name, tracker: unused_tracker.name))
  end

  it 'links a comparison that answers 200 on both matrices' do
    own_workflow(developer)
    own_workflow(developer, ProjectWorkflowScope::PERMISSIONS)

    %w[edit permissions].each do |rule_type|
      hrefs = link(admin_matrix(rule_type: rule_type, roles: [developer.id]), %r{/workflow/compare})

      expect(hrefs.size).to eq(1), rule_type
      expect(follow(hrefs.first)).to have_http_status(:ok)
    end
  end

  it 'offers no comparison for an archived project, whose screens answer 403' do
    own_workflow(developer)
    project.archive

    page = admin_matrix(roles: [developer.id])

    expect(link(page, %r{/workflow/(graph|compare)})).to be_empty
  end

  it 'links a generic diagram for Role = all that answers 200' do
    hrefs = link(admin_matrix(projects: ['global']), %r{project_workflow_rules/graph})

    expect(hrefs.size).to eq(1)
    expect(follow(hrefs.first)).to have_http_status(:ok)
  end

  it 'links the comparison of a closed project, which still answers 200' do
    own_workflow(developer)
    project.close

    hrefs = link(admin_matrix(roles: [developer.id]), %r{/workflow/(graph|compare)})

    expect(hrefs.size).to eq(2)
    hrefs.each { |href| expect(follow(href)).to have_http_status(:ok), href }
  end

  it 'leaves every link the matrix offers answering 200, for each role and tracker alone' do
    own_workflow(developer)
    Role.non_member.add_permission!(:add_issues)
    Role.anonymous.add_permission!(:add_issues)
    roles = [manager, developer, memberless, Role.non_member, Role.anonymous]
    trackers = [tracker, unused_tracker]

    offered = roles.product(trackers).to_h do |role, each_tracker|
      hrefs = link(admin_matrix(roles: [role.id], trackers: [each_tracker.id]), %r{/workflow/(graph|compare)})
      hrefs.each do |href|
        expect(follow(href)).to have_http_status(:ok), "#{role.name} / #{each_tracker.name}: #{href}"
      end
      [[role.name, each_tracker.name], hrefs.map { |href| href[%r{/workflow/(\w+)}, 1] }]
    end

    expect(offered.reject { |_, kinds| kinds.empty? }).to eq(
      [manager.name, tracker.name] => %w[graph], [developer.name, tracker.name] => %w[graph compare]
    )
  end
end
