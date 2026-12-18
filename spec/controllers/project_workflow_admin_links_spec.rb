# frozen_string_literal: true

require_relative '../spec_helper'

# Administration -> Project workflows, a selection that names one workflow
# (Jan, 2026-12-18, option A): the Diagram and Compare links the project's own
# matrix carries, and a drawing of the generic workflow, which has no project
# screen to be drawn on. A selection of several workflows gets neither; the
# stacked view Jan asked about was measured and is not built (DECISIONS).
describe ProjectWorkflowRulesController, type: :controller do
  fixtures :projects, :roles, :trackers, :issue_statuses, :users, :members,
           :member_roles, :enabled_modules, :projects_trackers

  render_views

  let(:project) { projects(:projects_001) }
  let(:other_project) { projects(:projects_002) }
  let(:role) { roles(:roles_001) }
  let(:second_role) { roles(:roles_002) }
  let(:tracker) { trackers(:trackers_001) }
  let(:second_tracker) { trackers(:trackers_002) }
  let(:new_status) { issue_statuses(:issue_statuses_001) }
  let(:assigned) { issue_statuses(:issue_statuses_002) }
  let(:closed) { issue_statuses(:issue_statuses_005) }

  before do
    @request.session[:user_id] = 1
    RedmineProjectWorkflows::Services::Resolver.reset_cache!
  end

  # The switch is a setting, and Redmine caches settings past the rollback.
  after { Setting.clear_cache }

  def contextual_hrefs
    css_select('#content div.contextual a').map { |a| a['href'] }
  end

  def matrix_params(projects: ['global'], trackers: [tracker], roles: [role])
    { project_id: projects.map(&:to_s), tracker_id: trackers.map { |t| t.id.to_s },
      role_id: roles.map { |r| r.id.to_s } }
  end

  def generic_graph_path
    graph_project_workflow_rules_path(tracker_id: [tracker.id], role_id: [role.id])
  end

  def project_graph_path(roles = [role])
    project_workflow_graph_path(project, tracker_id: tracker.id, role_id: roles.map(&:id))
  end

  def compare_path(rule_type)
    project_workflow_compare_path(project, tracker_id: tracker.id, role_id: role.id, rule_type: rule_type)
  end

  describe 'the links on the matrices' do
    it 'offers the generic drawing, and no comparison, for the generic workflow alone' do
      get :edit, params: matrix_params

      expect(contextual_hrefs).to include(generic_graph_path)
      expect(contextual_hrefs.grep(%r{/workflow/compare})).to be_empty
    end

    it "offers the project's drawing, and no comparison, for one project that inherits" do
      get :edit, params: matrix_params(projects: [project.id])

      expect(contextual_hrefs).to include(project_graph_path)
      expect(contextual_hrefs.grep(%r{/workflow/compare})).to be_empty
    end

    it 'offers both for one project with its own workflow, on the matrix it is on' do
      give_own_workflow(project, tracker, role, ProjectWorkflowScope::PERMISSIONS)

      get :permissions, params: matrix_params(projects: [project.id])

      expect(contextual_hrefs).to include(project_graph_path, compare_path(ProjectWorkflowScope::PERMISSIONS))
    end

    it 'offers the drawing for every selected role, and no comparison, for several roles' do
      give_own_workflow(project, tracker, role)
      give_own_workflow(project, tracker, second_role)

      get :edit, params: matrix_params(projects: [project.id], roles: [role, second_role])

      expect(contextual_hrefs).to include(project_graph_path([role, second_role]))
      expect(contextual_hrefs.grep(%r{/workflow/compare})).to be_empty
    end

    it 'offers neither for several workflows, several trackers, or the generic workflow beside a project' do
      [matrix_params(projects: [project.id, other_project.id]),
       matrix_params(projects: ['global', project.id]),
       matrix_params(projects: ['all']),
       matrix_params(trackers: [tracker, second_tracker])].each do |params|
        get :edit, params: params

        offered = contextual_hrefs.grep(%r{/workflow/(graph|compare)|project_workflow_rules/graph})
        expect(offered).to be_empty, params.inspect
      end
    end

    it 'offers no drawing while the drawing is switched off' do
      Setting.plugin_redmine_project_workflows = { 'graph_enabled' => '0' }

      get :edit, params: matrix_params

      expect(contextual_hrefs.grep(/graph/)).to be_empty
    end
  end

  describe 'the drawing of the generic workflow' do
    it 'draws the generic rows and none of a project that has its own' do
      WorkflowTransition.create!(tracker_id: tracker.id, role_id: role.id, project_id: nil,
                                 old_status_id: new_status.id, new_status_id: assigned.id)
      give_own_workflow(project, tracker, role)
      WorkflowTransition.create!(tracker_id: tracker.id, role_id: role.id, project_id: project.id,
                                 old_status_id: new_status.id, new_status_id: closed.id)

      get :graph, params: { tracker_id: [tracker.id], role_id: [role.id] }

      expect(response).to have_http_status(:ok)
      expect(assigns(:graph).stored_edges.map { |edge| [edge.old_status_id, edge.new_status_id] })
        .to eq([[new_status.id, assigned.id]])
      expect(css_select('div.project-workflow-graph[data-project-workflow-graph]')).not_to be_empty
      expect(css_select('table.project-workflow-graph-transitions')).not_to be_empty
    end

    it 'names the generic workflow in its heading and leads back to its matrix' do
      get :graph, params: { tracker_id: [tracker.id], role_id: [role.id] }

      expect(css_select('#content h2').first.text).to include(I18n.t(:label_project_workflows_global))
      expect(contextual_hrefs)
        .to include(edit_project_workflow_rules_path(project_id: ['global'], tracker_id: [tracker.id],
                                                     role_id: [role.id]))
    end

    it 'answers 404 for more than one tracker' do
      get :graph, params: { tracker_id: [tracker.id, second_tracker.id], role_id: [role.id] }

      expect(response).to have_http_status(:not_found)
    end

    it 'answers 404 while the drawing is switched off' do
      Setting.plugin_redmine_project_workflows = { 'graph_enabled' => '0' }

      get :graph, params: { tracker_id: [tracker.id], role_id: [role.id] }

      expect(response).to have_http_status(:not_found)
    end

    it 'sends an anonymous visitor to the login page' do
      @request.session[:user_id] = nil

      get :graph, params: { tracker_id: [tracker.id], role_id: [role.id] }

      expect(response).to redirect_to(%r{/login})
    end

    it 'answers a logged-in non-administrator with 403' do
      @request.session[:user_id] = 2

      get :graph, params: { tracker_id: [tracker.id], role_id: [role.id] }

      expect(response).to have_http_status(:forbidden)
    end
  end
end
