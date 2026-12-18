# frozen_string_literal: true

require_relative '../spec_helper'

# WP4: the project settings tab, tested where it actually lives -- on core's own
# project settings page. Since 2026-12-18 it opens the edit screen; the overview
# it used to be is project_workflow_summary_spec.rb.
#
# The last group is the one that matters most. The plugin extends
# `project_settings_tabs` in ProjectsController's helper chain and deliberately
# never inside `ProjectsHelper`, because many Redmine plugins take that method
# over with an alias chain and would copy a prepended override into their
# `_without_` alias, losing its `super` and core's own tabs with it. That is a
# measured failure in `redmine_ai_triage` (its K-29), not a hypothesis.
describe ProjectsController, type: :controller do
  fixtures :projects, :roles, :trackers, :issue_statuses, :users, :members,
           :member_roles, :enabled_modules, :projects_trackers

  let(:project) { projects(:projects_001) }
  let(:role) { roles(:roles_001) }
  let(:tracker) { trackers(:trackers_001) }
  let(:developer) { roles(:roles_002) }

  def log_in(user_id, *permissions)
    role.add_permission!(*permissions) if permissions.any?
    @request.session[:user_id] = user_id
  end

  # Exactly the shape the neighbouring plugins use: a `_without_` copy of the
  # method that was there, and the real name pointing at a `_with_` that calls
  # it.
  #
  # The copy is taken from ProjectsHelper's **own** definition rather than with
  # `alias_method`, and that difference is what makes this faithful.
  # `alias_method` resolves through `ProjectsHelper.ancestors`, so at spec time
  # it would copy whatever sits at the front; in a real installation the alias
  # chain runs from a plugin's `init.rb` and copies core's method, landing below
  # anything applied later. Reproducing that position is the point.
  def with_neighbour_alias_chain
    own = ProjectsHelper.instance_method(:project_settings_tabs)
    own = own.super_method until own.owner == ProjectsHelper

    ProjectsHelper.class_eval do
      define_method(:project_settings_tabs_without_neighbour, own)
      def project_settings_tabs_with_neighbour
        project_settings_tabs_without_neighbour + [{ name: 'neighbour', label: :label_general }]
      end
      alias_method :project_settings_tabs, :project_settings_tabs_with_neighbour
    end
    yield
  ensure
    ProjectsHelper.class_eval do
      alias_method :project_settings_tabs, :project_settings_tabs_without_neighbour
      remove_method :project_settings_tabs_without_neighbour
      remove_method :project_settings_tabs_with_neighbour
    end
  end

  describe 'the tab' do
    render_views

    it 'is absent for somebody who may not view the workflow' do
      log_in(2, :edit_project)

      get :settings, params: { id: project.id }

      expect(response.body).not_to include('tab-project_workflows')
    end

    def tab
      css_select('#tab-content-project_workflows').first
    end

    def selection_form
      tab.css('form.project-workflow-selection').first
    end

    def options_of(name)
      selection_form.css("select[name='#{name}'] option").map { |option| [option.text, option['selected'].present?] }
    end

    # Jan, 2026-12-18: the tab opens on the edit screen, the way core's
    # Administration -> Workflow does -- a role and a tracker, Edit, and no
    # matrix until Edit. Red on the code before, which opened on the list.
    it 'opens on the edit screen: a role and a tracker of this project, Edit, and no matrix yet' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(selection_form['action']).to eq(project_workflow_transitions_path(project))
      expect(selection_form['method']).to eq('get')
      # Core's default: the first of each list selected, nothing drawn yet.
      expect(options_of('role_id')).to eq([[role.name, true], [developer.name, false]])
      expect(options_of('tracker_id')).to eq(
        project.trackers.sorted.map.with_index { |enabled, index| [enabled.name, index.zero?] }
      )
      expect(selection_form.css('input[type=submit]').map { |input| input['value'] }).to eq([I18n.t(:button_edit)])
      expect(selection_form.css('input[type=checkbox][name=used_statuses_only]').first['checked']).to be_present
      expect(tab.css('#workflow_form, table.transitions-always, table.project-workflow-settings')).to be_empty
    end

    it 'leads to its summary from the contextual area' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(tab.css('div.contextual a').map { |a| [a.text.squish, a['href']] })
        .to eq([[I18n.t(:field_summary), project_workflow_summary_path(project)]])
    end

    def inner_tabs
      tab.css('div.tabs a').map { |a| [a.text.squish, a['href'], a['class']] }
    end

    # Jan, 2026-12-18 (option B): both matrices are tabs before anything is
    # chosen, Status transitions selected, as on core's workflows/edit. Red on
    # a958c88, whose landing had no tabs.
    it 'shows both matrices as tabs on the landing, Status transitions selected, no selection carried' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(inner_tabs).to eq(
        [[I18n.t(:label_status_transitions), settings_project_path(project, tab: 'project_workflows'), 'selected'],
         [I18n.t(:label_fields_permissions),
          settings_project_path(project, tab: 'project_workflows', rule_type: 'permissions'), nil]]
      )
    end

    it 'opens the Fields permissions tab of the landing with Edit leading to that matrix' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id, rule_type: 'permissions' }

      expect(inner_tabs.map { |text, _href, css| [text, css] })
        .to eq([[I18n.t(:label_status_transitions), nil], [I18n.t(:label_fields_permissions), 'selected']])
      expect(selection_form['action']).to eq(project_workflow_permissions_path(project))
      expect(tab.css('#workflow_form, table.transitions-always, table.project-workflow-settings')).to be_empty
    end

    it 'treats any other rule_type as the Status transitions tab' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id, rule_type: 'bogus' }

      expect(inner_tabs.map(&:last)).to eq(['selected', nil])
      expect(selection_form['action']).to eq(project_workflow_transitions_path(project))
    end

    # F05: the role list is the one the matrix accepts, so a workflow already in
    # force for a role without members here can be opened from the tab.
    it 'offers a role with no member that already has a scope' do
      log_in(2, :view_project_workflow_rules)
      give_own_workflow(project, tracker, roles(:roles_005))

      get :settings, params: { id: project.id }

      expect(options_of('role_id').map(&:first)).to include(roles(:roles_005).name)
      expect(options_of('role_id').map(&:first)).not_to include(roles(:roles_004).name)
    end

    it 'says there is nothing to configure for a project without trackers, and offers no form' do
      log_in(2, :view_project_workflow_rules)
      project.trackers = []

      get :settings, params: { id: project.id }

      expect(tab.css('p.nodata').text.squish).to eq(I18n.t(:text_project_workflow_tab_nothing_to_configure))
      expect(tab.css('form.project-workflow-selection, div.contextual, div.tabs')).to be_empty
    end

    # ProjectsController#update calls the settings method itself and then renders
    # its view. The tab's lists come from a helper rather than from that method,
    # so this path needs nothing of its own -- which is exactly what it asserts.
    it 'is there when a failed save re-renders the settings page' do
      log_in(2, :edit_project, :view_project_workflow_rules)

      put :update, params: { id: project.id, project: { name: '' } }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('tab-project_workflows')
      expect(selection_form['action']).to eq(project_workflow_transitions_path(project))
    end

    # A permission that manages but does not view still opens the tab: the entry
    # names the action it leads to, not one of the two permissions. Since UX-13
    # the actions themselves are in the matrix head, one click away.
    it 'opens for somebody who may only manage it, on the edit screen' do
      log_in(2, :manage_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(response.body).to include('tab-project_workflows')
      expect(selection_form['action']).to eq(project_workflow_transitions_path(project))
    end

    it 'is absent once issue tracking is switched off for the project' do
      log_in(2, :view_project_workflow_rules, :edit_project)
      project.enabled_module_names = project.enabled_module_names - ['issue_tracking']

      get :settings, params: { id: project.id }

      expect(response.body).not_to include('tab-project_workflows')
    end
  end

  # The other load order, and the one that actually breaks a prepend: a plugin
  # whose init.rb runs *after* this one and uses a real `alias_method`. That
  # resolves the name through ProjectsHelper.ancestors, so with anything
  # prepended to ProjectsHelper it copies the *prepended* method -- and the
  # copy, now owned by ProjectsHelper, has no super to reach.
  #
  # Plugins load alphabetically, and `redmine_project_workflows` sorts before
  # `redmine_q...` and everything after it, so this is not a corner case.
  #
  # The `ensure` puts back ProjectsHelper's **own** body rather than aliasing the
  # name back to the `_without_` copy. On a host where another plugin has
  # prepended `project_settings_tabs` (redmine_contacts_helpdesk does), that copy
  # is the neighbour's prepended method, whose `super` reaches nothing once it
  # lives in ProjectsHelper -- and aliasing it back left every later example
  # rendering a settings page that raised (2026-10-14, the combined GEOxyz host).
  def with_later_neighbour_alias_chain
    own = ProjectsHelper.instance_method(:project_settings_tabs)
    own = own.super_method until own.owner == ProjectsHelper

    ProjectsHelper.class_eval do
      alias_method :project_settings_tabs_without_later, :project_settings_tabs
      def project_settings_tabs_with_later
        project_settings_tabs_without_later + [{ name: 'later', label: :label_general }]
      end
      alias_method :project_settings_tabs, :project_settings_tabs_with_later
    end
    yield
  ensure
    ProjectsHelper.class_eval do
      define_method(:project_settings_tabs, own)
      remove_method :project_settings_tabs_without_later
      remove_method :project_settings_tabs_with_later
    end
  end

  # Another plugin's module prepended to ProjectsHelper with its own
  # `project_settings_tabs`. A real `alias_method` after it copies that module's
  # method, which then has no `super` -- whatever this plugin does -- so the
  # example below cannot say anything about this plugin on such a host.
  def other_prepend_on_project_settings_tabs
    ProjectsHelper.ancestors.take_while { |mod| mod != ProjectsHelper }.find do |mod|
      mod.method_defined?(:project_settings_tabs, false) ||
        mod.private_method_defined?(:project_settings_tabs, false)
    end
  end

  describe 'living beside a plugin that takes the tab list over' do
    render_views

    # The behavioural half. While the tab list was extended with
    # ProjectsHelper.prepend, a neighbour's alias chain copied the plugin's
    # method into its `_without_` alias; that copy's `super` looked above
    # ProjectsHelper, where nothing answers, so core's own method dropped out of
    # the chain and every settings page raised NoMethodError.
    it 'keeps its own tab, the neighbour\'s and core\'s' do
      log_in(2, :view_project_workflow_rules)

      with_neighbour_alias_chain do
        get :settings, params: { id: project.id }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('tab-project_workflows')
        expect(response.body).to include('tab-neighbour')
        # Core's own tabs have to survive too: losing them was the other half of
        # the failure, and a page that renders is not the same as a page intact.
        expect(response.body).to include('tab-info')
      end
    end

    # The load order that broke it, reproduced with a real `alias_method`: a
    # plugin whose init.rb runs after this one. This is the example that fails
    # outright -- NoMethodError on every project's settings page -- the moment
    # the tab override goes back inside ProjectsHelper.
    it 'survives a neighbour that aliases after this plugin has applied' do
      prepended = other_prepend_on_project_settings_tabs
      if prepended
        skip "#{prepended} is prepended to ProjectsHelper; a later alias chain breaks on it, not on this plugin"
      end
      log_in(2, :view_project_workflow_rules)

      with_later_neighbour_alias_chain do
        get :settings, params: { id: project.id }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('tab-project_workflows')
        expect(response.body).to include('tab-later')
        expect(response.body).to include('tab-info')
      end
    end

    # The structural half, stated so that a refactor back to `prepend` fails
    # here rather than on somebody's settings page.
    it 'lives beside ProjectsHelper and never inside it' do
      ours = RedmineProjectWorkflows::Patches::ProjectsHelperPatch

      expect(ProjectsHelper.ancestors).not_to include(ours),
                                              'the override is inside ProjectsHelper again -- a neighbour alias ' \
                                              'chain will copy it and lose its super'

      chain = ProjectsController._helpers.ancestors
      expect(chain).to include(ours), 'the override is not in the controller helper chain at all'
      # Asserted rather than assumed: without it the comparison below would
      # compare against nil and fail as a confusing TypeError.
      expect(chain).to include(ProjectsHelper), 'core stopped putting ProjectsHelper in the chain'
      expect(chain.index(ours)).to be < chain.index(ProjectsHelper),
                                   'the override sits below ProjectsHelper, so its tab never reaches the page'
    end
  end
end
