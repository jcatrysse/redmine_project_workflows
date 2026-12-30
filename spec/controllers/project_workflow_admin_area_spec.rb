# frozen_string_literal: true

require_relative '../spec_helper'

# UX-01, UX-02 and UX-03 of the 2026-12-16 walk: the six screens of the plugin's
# administration area are one area. Each keeps *Project workflows* marked current
# in the administration menu, carries the area's contextual menu (leaving out the
# screen it is on), and names itself once in the browser title -- the way core's
# Roles screens and its permissions report do.
module ProjectWorkflowAdminAreaExamples
  AREA_PATHS = {
    summary: '/project_workflow_rules',
    copy: '/project_workflow_rules/copy',
    inventory: '/project_workflow_inventories',
    diagnostics: '/project_workflow_diagnostics'
  }.freeze

  def self.included(base)
    base.render_views
    base.fixtures :projects, :roles, :trackers, :issue_statuses, :users, :members, :member_roles
    base.before { @request.session[:user_id] = 1 }
  end

  def area_path(key)
    AREA_PATHS.fetch(key)
  end

  def admin_menu_current
    css_select('#admin-menu a.selected').map { |a| a.text.squish }
  end

  def contextual_hrefs
    css_select('#content div.contextual a').map { |a| a['href'] }
  end

  def html_title
    response.body[%r{<title>(.*?)</title>}m, 1].to_s.squish
  end
end

describe ProjectWorkflowInventoriesController, type: :controller do
  include ProjectWorkflowAdminAreaExamples

  it 'marks Project workflows current, and leads to the rest of the area' do
    get :index

    expect(admin_menu_current).to eq([I18n.t(:label_project_workflow_rules)])
    expect(contextual_hrefs).to include(area_path(:summary), area_path(:copy), area_path(:diagnostics),
                                        '/workflows/edit')
    expect(contextual_hrefs).not_to include(area_path(:inventory))
  end
end

describe ProjectWorkflowDiagnosticsController, type: :controller do
  include ProjectWorkflowAdminAreaExamples

  it 'marks Project workflows current, and leads to the rest of the area' do
    get :show

    expect(admin_menu_current).to eq([I18n.t(:label_project_workflow_rules)])
    expect(contextual_hrefs).to include(area_path(:summary), area_path(:copy), area_path(:inventory))
    expect(contextual_hrefs).not_to include(area_path(:diagnostics))
  end

  it 'names the page once in the browser title' do
    get :show

    expect(html_title.scan(I18n.t(:label_project_workflow_diagnostics)).size).to eq(1)
    expect(html_title).to start_with("#{I18n.t(:label_project_workflow_diagnostics)} - " \
                                     "#{I18n.t(:label_project_workflow_rules)}")
  end
end

describe ProjectWorkflowRulesController, type: :controller do
  include ProjectWorkflowAdminAreaExamples

  %i[index copy].each do |action|
    it "marks Project workflows current on #{action}" do
      get action

      expect(admin_menu_current).to eq([I18n.t(:label_project_workflow_rules)])
    end
  end

  %i[edit permissions].each do |action|
    it "marks Project workflows current on the #{action} matrix" do
      get action, params: { role_id: [1], tracker_id: [1] }

      expect(admin_menu_current).to eq([I18n.t(:label_project_workflow_rules)])
    end
  end
end

# Jan, 2026-12-18: the area opens on the edit screen, the way core's own
# Administration -> Workflow does -- the selectors, the project first, and no
# matrix until Edit -- with the summary as one of the contextual links. Red on
# the code before, where the menu opened the summary and the edit screen was
# headed by the generic workflow and the matrix before anything was chosen.
describe ProjectWorkflowRulesController, type: :controller do
  include ProjectWorkflowAdminAreaExamples

  def selection_form
    css_select('#content form[method=get]').first
  end

  def selected_option(name)
    selection_form.css("select[name='#{name}'] option[selected]").map(&:text)
  end

  def heading
    css_select('#content h2').first.text.squish
  end

  describe 'the edit screen as the way in' do
    it 'is what the administration menu opens' do
      get :edit

      expect(css_select('#admin-menu a.selected').map { |a| a['href'] }).to eq(['/project_workflow_rules/edit'])
    end

    it 'opens with the selectors, the project first, and no matrix, headed by the area alone' do
      get :edit

      expect(response).to have_http_status(:ok)
      expect(heading).to eq(I18n.t(:label_project_workflow_rules))
      expect(selection_form.css('select').map { |select| select['name'] })
        .to eq(%w[project_id[] role_id[] tracker_id[]])
      expect(selection_form.css('input[type=submit]').map { |input| input['value'] }).to eq([I18n.t(:button_edit)])
      expect(css_select('#workflow_form, table.transitions-always')).to be_empty
    end

    it 'starts on the generic workflow and on the first role and tracker, as core does' do
      get :edit

      expect(selected_option('project_id[]')).to eq([I18n.t(:label_project_workflows_global)])
      expect(selected_option('role_id[]')).to eq([Role.sorted.find(&:consider_workflow?).name])
      expect(selected_option('tracker_id[]')).to eq([Tracker.sorted.first.name])
    end

    # Jan, 2026-12-18 (option B), as core's workflows/edit: both matrices are
    # tabs before anything is chosen, carrying no selection, and the Fields
    # permissions one opens its own landing. Red on a958c88, whose landing
    # tabs carried the preselected Generic.
    it 'shows both matrices as tabs on the landing, Status transitions selected, no selection carried' do
      get :edit

      expect(css_select('#content div.tabs a').map { |a| [a.text.squish, a['href'], a['class']] }).to eq(
        [[I18n.t(:label_status_transitions), '/project_workflow_rules/edit', 'selected'],
         [I18n.t(:label_fields_permissions), '/project_workflow_rules/permissions', nil]]
      )

      get :permissions

      expect(response).to have_http_status(:ok)
      expect(css_select('#content div.tabs a.selected').map(&:text)).to eq([I18n.t(:label_fields_permissions)])
      expect(css_select('#workflow_form, table.fields_permissions')).to be_empty
    end

    it 'leads to the summary, the copy screen, the inventory, the diagnostics and core\'s screen' do
      get :edit

      expect(contextual_hrefs).to eq([area_path(:copy), area_path(:summary), area_path(:inventory),
                                      area_path(:diagnostics), '/workflows/edit'])
    end

    it 'keeps the selection in the address once Edit is pressed' do
      project = projects(:projects_001)

      get :edit, params: { project_id: [project.id.to_s], role_id: ['1'], tracker_id: ['2'] }

      expect(selected_option('project_id[]')).to eq([project.name])
      expect(selected_option('role_id[]')).to eq([Role.find(1).name])
      expect(selected_option('tracker_id[]')).to eq([Tracker.find(2).name])
      expect(heading).to eq("#{I18n.t(:label_project_workflow_rules)} » #{project.name} » " \
                            "#{I18n.t(:label_status_transitions)}")
      expect(css_select('#content h2 a').first['href']).to eq('/project_workflow_rules/edit')
      permissions_tab = css_select('div.tabs a').map { |a| a['href'] }.find { |href| href.include?('permissions') }
      expect(Rack::Utils.parse_query(URI.parse(permissions_tab).query))
        .to include('project_id[]' => project.id.to_s, 'role_id[]' => '1', 'tracker_id[]' => '2')
    end

    it 'is refused to a member who may manage project workflows, being Administration' do
      roles(:roles_001).add_permission!(:view_project_workflow_rules, :manage_project_workflow_rules)
      @request.session[:user_id] = 2

      get :edit

      expect(response).to have_http_status(:forbidden)
    end
  end

  %i[edit permissions].each do |action|
    it "keeps the project list inside the page on #{action} when a project has a long name" do
      get action

      expect(css_select('select#project_id').first['style']).to include('max-width: 100%')
    end
  end

  describe 'the summary' do
    it 'is headed as a page of the area, leading back to the edit screen' do
      get :index

      expect(heading).to eq("#{I18n.t(:label_project_workflow_rules)} » #{I18n.t(:field_summary)}")
      expect(css_select('#content h2 a').map { |a| a['href'] }).to eq(['/project_workflow_rules/edit'])
    end

    it 'opens the edit screen with the selection of a count filled in' do
      project = projects(:projects_001)
      get :index, params: { project_id: [project.id.to_s] }
      href = css_select('table.list td a').first['href']

      get :edit, params: Rack::Utils.parse_nested_query(URI.parse(href).query)

      expect(URI.parse(href).path).to eq('/project_workflow_rules/edit')
      expect(selected_option('project_id[]')).to eq([project.name])
      expect(selected_option('role_id[]')).to eq([Role.sorted.find(&:consider_workflow?).name])
      expect(selected_option('tracker_id[]')).to eq([Tracker.sorted.first.name])
      expect(css_select('#workflow_form, p.project-workflow-readonly')).to be_present
    end
  end
end

# UX-04: the entry sits directly after core's own *Workflow*, wherever the
# plugin happens to load among its neighbours.
describe 'the administration menu' do
  it 'puts Project workflows right after Workflow' do
    names = Redmine::MenuManager.items(:admin_menu).children.map(&:name)

    expect(names.index(:project_workflow_rules)).to eq(names.index(:workflows) + 1)
  end
end
