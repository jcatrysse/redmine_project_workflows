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

# UX-04: the entry sits directly after core's own *Workflow*, wherever the
# plugin happens to load among its neighbours.
describe 'the administration menu' do
  it 'puts Project workflows right after Workflow' do
    names = Redmine::MenuManager.items(:admin_menu).children.map(&:name)

    expect(names.index(:project_workflow_rules)).to eq(names.index(:workflows) + 1)
  end
end
