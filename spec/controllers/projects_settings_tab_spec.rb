# frozen_string_literal: true

require_relative '../spec_helper'

# WP4: the project settings tab, tested where it actually lives -- on core's own
# project settings page.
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

  describe 'the rows' do
    render_views

    def rendered_pairs
      response.body.scan(%r{workflow/transitions\?role_id=(\d+)&amp;tracker_id=(\d+)})
              .map { |role_id, tracker_id| [tracker_id.to_i, role_id.to_i] }.uniq
    end

    it 'are one per tracker the project has enabled times role with members in it' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(response).to have_http_status(:ok)
      expect(rendered_pairs).to eq(project.trackers.sorted.flat_map do |enabled|
        [[enabled.id, role.id], [enabled.id, developer.id]]
      end)
    end

    # UX-13 and UX-14 of the 2026-12-16 walk. The tab rendered every action in
    # every cell -- thirty copies of the same two long links on a project with
    # three trackers and five roles -- and a bare 0 was the only way into a
    # workflow that follows the generic one. It is now an overview, the way
    # Settings -> Members is. These replace the four examples that pinned the
    # pipes and blocks *inside* a cell (finding F01 of 2026-08-29-claude-browser):
    # those cells no longer hold links and actions to separate.
    describe 'as an overview' do
      before { log_in(2, :view_project_workflow_rules, :manage_project_workflow_rules) }

      def rows
        css_select('table.project-workflow-settings tr.project-workflow-row')
      end

      it 'groups the lines by tracker, one line per role' do
        get :settings, params: { id: project.id }

        groups = css_select('table.project-workflow-settings tr.group span.name').map(&:text)
        expect(groups).to eq(project.trackers.sorted.map(&:name))
        expect(rows.size).to eq(rendered_pairs.size)
      end

      it 'links the role name into its transitions matrix' do
        get :settings, params: { id: project.id }

        first = rows.first.css('td.name a').first
        expect(first.text).to eq(role.name)
        expect(first['href']).to eq(project_workflow_transitions_path(project, role_id: role.id,
                                                                               tracker_id: tracker.id))
      end

      it 'offers no action to take over, empty or give back a workflow, which the matrix head offers' do
        give_own_workflow(project, tracker, role)

        get :settings, params: { id: project.id }

        expect(response.body).not_to include('project-workflow-scope-actions')
        expect(response.body).not_to include(ERB::Util.html_escape(I18n.t(:button_project_workflow_enable_copy)))
        expect(response.body).not_to include(ERB::Util.html_escape(I18n.t(:button_project_workflow_inherit)))
      end

      it 'shows the rule count as text beside an own workflow, and no number for one that inherits' do
        give_own_workflow(project, tracker, role)
        WorkflowTransition.create!(tracker_id: tracker.id, role_id: role.id, project_id: project.id,
                                   old_status_id: issue_statuses(:issue_statuses_001).id,
                                   new_status_id: issue_statuses(:issue_statuses_002).id)

        get :settings, params: { id: project.id }

        own = rows.first.css('td.project-workflow-transitions').first
        expect(own.css('a').map(&:text)).to eq([I18n.t(:label_project_workflow_state_own)])
        expect(own.css('span.project-workflow-rule-count').text).to eq(
          I18n.t(:label_project_workflow_rule_count, count: 1)
        )
        inheriting = rows.last.css('td.project-workflow-transitions').first
        expect(inheriting.css('span.project-workflow-rule-count')).to be_empty
      end

      it 'puts the diagram and the comparison at the end of the line as icons' do
        give_own_workflow(project, tracker, role)

        get :settings, params: { id: project.id }

        buttons = rows.first.css('td.buttons a')
        expect(buttons.map { |a| a['class'].split & %w[project-workflow-graph-link project-workflow-compare-link] })
          .to eq([['project-workflow-graph-link'], ['project-workflow-compare-link']])
        expect(buttons.map { |a| a['title'] }).to all(be_present)
      end
    end

    # The builtin roles have no members anywhere, so a project never sees them;
    # deciding the workflow for the people who are not its members stays a
    # system administrator's job.
    it 'leave out a role that has no member in this project' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id }

      role_ids = rendered_pairs.map(&:last).uniq
      expect(role_ids).not_to include(roles(:roles_003).id)
      expect(role_ids).not_to include(roles(:roles_004).id)
    end

    # F05. The rule above is about the *offer* to take a workflow over, and it
    # stands. What it must not do is hide a workflow that is already in force: an
    # administrator can give a project its own workflow for Non member or
    # Anonymous from Administration -> Workflow, and the last member holding an
    # ordinary role can leave. Either way the project ran its own workflow for a
    # role its own Workflow tab did not mention, and there was no path from the
    # screen that is meant to answer "why can nobody move issues here" to the
    # state that causes it.
    it 'include a role with no member that already has a scope' do
      log_in(2, :view_project_workflow_rules)
      give_own_workflow(project, tracker, roles(:roles_005))

      get :settings, params: { id: project.id }

      expect(rendered_pairs).to include([tracker.id, roles(:roles_005).id])
    end

    # ...and only for the tracker and rule type it actually has a scope for --
    # the row exists because the scope does, not because the role does.
    it 'do not include a role with no member and no scope anywhere in the project' do
      log_in(2, :view_project_workflow_rules)
      give_own_workflow(project, tracker, roles(:roles_005))

      get :settings, params: { id: project.id }

      expect(rendered_pairs.map(&:last).uniq).not_to include(roles(:roles_004).id)
    end

    # Decision A of 2026-08-26, unchanged: the project screen does not offer to
    # give such a role a workflow of its own. The row is there to be undone.
    it 'do not offer to take a new workflow over for such a role' do
      log_in(2, :view_project_workflow_rules, :manage_project_workflow_rules)
      give_own_workflow(project, tracker, roles(:roles_005))

      get :settings, params: { id: project.id }

      enable_links = response.body.scan(
        /project_workflow_scopes\?[^"']*role_id=#{roles(:roles_005).id}[^"']*source=copy/
      )
      expect(enable_links).to be_empty
    end

    # G6. The tab renders on every visit to project settings, so its cost has to
    # be a fixed number of collection queries rather than one per row. F05 added
    # two queries to it -- the scopes of this project, and the roles they name --
    # and this asserts the property the number is worth having: adding trackers
    # and roles does not add queries, and asking each row whether its role is
    # offered costs nothing after the first.
    it 'cost the same number of queries however many rows they have' do
      log_in(2, :view_project_workflow_rules, :manage_project_workflow_rules)
      give_own_workflow(project, tracker, roles(:roles_005))
      helper = Object.new.extend(ProjectWorkflowsHelper)

      counted = []
      counter = lambda do |*, payload|
        counted << payload[:sql] unless payload[:name] == 'SCHEMA' ||
                                        payload[:sql].match?(/\A\s*(BEGIN|COMMIT|ROLLBACK|SAVEPOINT|RELEASE)/)
      end
      rows = nil
      ActiveSupport::Notifications.subscribed(counter, 'sql.active_record') do
        rows = helper.project_workflow_settings_rows(project)
        rows.each { |row| helper.project_workflow_role_offered?(project, row.role) }
      end

      # Nine rows here, and the measured cost is eight queries; a bound of nine
      # leaves room for the audit line's user lookup while still failing
      # decisively on a per-row query, which would put this at seventeen.
      expect(rows.size).to be >= 7
      expect(counted.size).to be <= 9
    end

    it "name the state and the project's own rule count per kind of rule" do
      log_in(2, :view_project_workflow_rules)
      give_own_workflow(project, tracker, role)
      WorkflowTransition.create!(tracker_id: tracker.id, role_id: role.id, project_id: project.id,
                                 old_status_id: issue_statuses(:issue_statuses_001).id,
                                 new_status_id: issue_statuses(:issue_statuses_002).id)

      get :settings, params: { id: project.id }

      expect(response.body).to include(ERB::Util.html_escape(I18n.t(:label_project_workflow_state_own)))
      expect(response.body).to include(ERB::Util.html_escape(I18n.t(:label_project_workflow_state_inherits)))
    end

    # ProjectsController#update calls the settings method itself and then renders
    # its view. The rows come from a helper rather than from that method, so this
    # path needs nothing of its own -- which is exactly what it asserts.
    it 'are there when a failed save re-renders the settings page' do
      log_in(2, :edit_project, :view_project_workflow_rules)

      put :update, params: { id: project.id, project: { name: '' } }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('tab-project_workflows')
      transitions = project_workflow_transitions_path(project, tracker_id: tracker.id, role_id: role.id)
      expect(response.body).to include(ERB::Util.html_escape(transitions))
    end
  end

  describe 'the tab' do
    render_views

    it 'is absent for somebody who may not view the workflow' do
      log_in(2, :edit_project)

      get :settings, params: { id: project.id }

      expect(response.body).not_to include('tab-project_workflows')
    end

    it 'lists the combinations, with a link into each matrix' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(response.body).to include('tab-project_workflows')
      expect(response.body).to include(ERB::Util.html_escape(I18n.t(:label_project_workflow_state_inherits)))
      # The route helpers themselves, so the assertion cannot drift from the
      # links: what the tab renders has to be openable as it stands.
      transitions = project_workflow_transitions_path(project, tracker_id: tracker.id, role_id: role.id)
      permissions = project_workflow_permissions_path(project, tracker_id: tracker.id, role_id: role.id)
      expect(response.body).to include(ERB::Util.html_escape(transitions))
      expect(response.body).to include(ERB::Util.html_escape(permissions))
    end

    # WP14. The drawing is a feature an installation can turn off, and the tab is
    # its main entry point: with the switch off no link to it is offered anywhere
    # -- here, on the matrix header, or on the issue form's panel -- because all
    # three go through ProjectWorkflowGraphsHelper#project_workflow_graph_link.
    # Red on the code before WP14, which offered the link whatever the setting
    # said.
    it 'offers the drawing while the drawing is switched on' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(response.body).to include('project-workflow-graph-link')
    ensure
      Setting.clear_cache
    end

    it 'offers no link to the drawing once it is switched off' do
      Setting.plugin_redmine_project_workflows = { 'graph_enabled' => '0' }
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(response.body).to include('tab-project_workflows')
      expect(response.body).not_to include('project-workflow-graph-link')
    ensure
      Setting.clear_cache
    end

    # WP6: the same audit line the administration inventory carries, on the tab
    # a project manager actually looks at.
    it 'says who last changed a workflow the project owns' do
      log_in(2, :view_project_workflow_rules)
      RedmineProjectWorkflows::Services::ScopeWriter.enable(
        project_ids: [project.id], tracker_ids: [tracker.id], role_ids: [role.id],
        rule_type: ProjectWorkflowScope::TRANSITIONS, copy_generic: false,
        user: users(:users_003)
      )

      get :settings, params: { id: project.id }

      expect(response.body).to include('project-workflow-scope-audit')
      # Scoped to the audit element, not to the page: dlopper is a member of
      # this project, so core's own Members tab renders that name into the same
      # response whatever the audit line says. The unscoped assertion this
      # replaces passed for that reason.
      expect(css_select('span.project-workflow-scope-audit').to_s)
        .to include(users(:users_003).name)
    end

    it 'says nothing about a combination the project inherits' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(response.body).to include('tab-project_workflows')
      expect(response.body).not_to include('project-workflow-scope-audit')
    end

    # WP6: the second of the comparison's three entry points.
    it 'links to the comparison for a workflow the project owns' do
      log_in(2, :view_project_workflow_rules)
      give_own_workflow(project, tracker, role, ProjectWorkflowScope::TRANSITIONS)

      get :settings, params: { id: project.id }

      path = project_workflow_compare_path(project, tracker_id: tracker.id, role_id: role.id,
                                                    rule_type: ProjectWorkflowScope::TRANSITIONS)
      expect(response.body).to include(ERB::Util.html_escape(path))
    end

    it 'does not link to the comparison for a combination the project inherits' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(response.body).to include('tab-project_workflows')
      expect(response.body).not_to include('project-workflow-compare-link')
    end

    it 'offers no action to somebody who may only view the workflow' do
      log_in(2, :view_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(response.body).not_to include(ERB::Util.html_escape(I18n.t(:button_project_workflow_enable_copy)))
    end

    # A permission that manages but does not view still opens the tab: the entry
    # names the action it leads to, not one of the two permissions. Since UX-13
    # the actions themselves are in the matrix head, one click away.
    it 'opens for somebody who may only manage it, with every combination linked into its matrix' do
      log_in(2, :manage_project_workflow_rules)

      get :settings, params: { id: project.id }

      expect(response.body).to include('tab-project_workflows')
      transitions = project_workflow_transitions_path(project, tracker_id: tracker.id, role_id: role.id)
      expect(response.body).to include(ERB::Util.html_escape(transitions))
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
