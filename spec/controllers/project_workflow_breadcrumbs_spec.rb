# frozen_string_literal: true

require_relative '../spec_helper'

# UX-15 and UX-20 of the 2026-12-16 walk. The project screens -- both matrices,
# the comparison and the drawing -- were headed *Workflow*, *Workflow
# comparison* and *Workflow diagram*, with one browser title for every matrix
# and the way back a *Settings* link only; and the tab they belong to was called
# *Workflow*, beside redmine_custom_workflows' *Custom workflows*. Each screen
# now names the way back and what it is about, and the tab says what it governs.
describe ProjectWorkflowsController, type: :controller do
  render_views
  fixtures :projects, :roles, :trackers, :issue_statuses, :users, :members,
           :member_roles, :enabled_modules, :projects_trackers

  let(:project) { projects(:projects_001) }
  let(:role) { roles(:roles_001) }
  let(:tracker) { trackers(:trackers_001) }
  let(:tab) { I18n.t(:label_project_workflow_tab) }
  let(:item) { "#{tracker.name} · #{role.name}" }

  before do
    role.add_permission!(:view_project_workflow_rules)
    @request.session[:user_id] = 2
    give_own_workflow(project, tracker, role)
    WorkflowTransition.create!(tracker_id: tracker.id, role_id: role.id, project_id: project.id,
                               old_status_id: 1, new_status_id: 2)
  end

  def heading
    css_select('#content h2').first.text.squish
  end

  def html_title
    response.body[%r{<title>(.*?)</title>}m, 1].to_s.squish
  end

  def crumb_hrefs
    css_select('#content h2 a').map { |a| a['href'] }
  end

  it 'names the way back and the matrix on the transitions matrix' do
    get :transitions, params: { project_id: project.id, tracker_id: tracker.id, role_id: role.id }

    expect(heading).to eq("#{I18n.t(:label_settings)} » #{tab} » #{item} » #{I18n.t(:label_status_transitions)}")
    expect(crumb_hrefs).to all(eq("/projects/#{project.identifier}/settings/project_workflows"))
    expect(html_title).to start_with("#{I18n.t(:label_status_transitions)} - #{item} - #{tab}")
  end

  it 'names the field permissions matrix apart from the transitions one' do
    get :permissions, params: { project_id: project.id, tracker_id: tracker.id, role_id: role.id }

    expect(heading).to end_with("#{item} » #{I18n.t(:label_fields_permissions)}")
  end

  # UX-17: core's rule for a user with several roles, said where field
  # permissions are set, and only there.
  it 'explains on the field permissions matrix how several roles combine' do
    get :permissions, params: { project_id: project.id, tracker_id: tracker.id, role_id: role.id }
    expect(response.body).to include(ERB::Util.html_escape(I18n.t(:text_project_workflow_permissions_several_roles)))

    get :transitions, params: { project_id: project.id, tracker_id: tracker.id, role_id: role.id }
    expect(response.body).not_to include(ERB::Util.html_escape(I18n.t(:text_project_workflow_permissions_several_roles)))
  end

  it 'names the comparison, and leads to the matrix and the drawing' do
    get :compare, params: { project_id: project.id, tracker_id: tracker.id, role_id: role.id,
                            rule_type: ProjectWorkflowScope::TRANSITIONS }

    expect(heading).to eq("#{I18n.t(:label_settings)} » #{tab} » #{item} » " \
                          "#{I18n.t(:label_project_workflow_comparison)}")
    expect(css_select('div.contextual a.project-workflow-graph-link')).not_to be_empty
  end

  it 'names the drawing, and with one role leads to its matrix and its comparison' do
    get :graph, params: { project_id: project.id, tracker_id: tracker.id, role_id: [role.id] }

    expect(heading).to eq("#{I18n.t(:label_settings)} » #{tab} » #{tracker.name} » " \
                          "#{I18n.t(:label_project_workflow_graph)}")
    links = css_select('div.contextual a').map { |a| a['href'] }
    expect(links).to include(project_workflow_transitions_path(project, tracker_id: tracker.id, role_id: role.id))
    expect(css_select('div.contextual a.project-workflow-compare-link')).not_to be_empty
  end
end

describe ProjectsController, type: :controller do
  render_views
  fixtures :projects, :roles, :trackers, :issue_statuses, :users, :members,
           :member_roles, :enabled_modules, :projects_trackers

  it 'calls the settings tab what it governs, not core\'s Workflow' do
    roles(:roles_001).add_permission!(:view_project_workflow_rules)
    @request.session[:user_id] = 2

    get :settings, params: { id: projects(:projects_001).id }

    expect(css_select('#tab-project_workflows').first.text.squish).to eq('Project-specific workflows')
  end
end
