# frozen_string_literal: true

require_relative '../spec_helper'

# The project's *Summary* page: the overview of every tracker and role the
# project has a say in, which was the settings tab itself until Jan had the tab
# open the edit screen (2026-12-18). The examples are the ones that used to ask
# the settings page, unchanged except for the page they ask.
describe ProjectWorkflowsController, type: :controller do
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

  describe 'the page' do
    render_views

    it 'is headed as a page of the tab, and leads back to it' do
      log_in(2, :view_project_workflow_rules)

      get :summary, params: { project_id: project.id }

      expect(response).to have_http_status(:ok)
      tab = I18n.t(:label_project_workflow_tab)
      expect(css_select('#content h2').first.text.squish)
        .to eq("#{I18n.t(:label_settings)} » #{tab} » #{I18n.t(:field_summary)}")
      expect(css_select('#content h2 a').map { |a| a['href'] })
        .to all(eq("/projects/#{project.identifier}/settings/project_workflows"))
      expect(css_select('#main-menu a.selected').map { |a| a['class'].split }.flatten).to include('settings')
    end

    it 'is refused to a member without either permission' do
      log_in(2, :edit_project)

      get :summary, params: { project_id: project.id }

      expect(response).to have_http_status(:forbidden)
    end

    it 'opens for somebody who may only manage the workflow' do
      log_in(2, :manage_project_workflow_rules)

      get :summary, params: { project_id: project.id }

      expect(response).to have_http_status(:ok)
      expect(css_select('table.project-workflow-settings')).to be_present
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

      get :summary, params: { project_id: project.id }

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
        get :summary, params: { project_id: project.id }

        groups = css_select('table.project-workflow-settings tr.group span.name').map(&:text)
        expect(groups).to eq(project.trackers.sorted.map(&:name))
        expect(rows.size).to eq(rendered_pairs.size)
      end

      it 'links the role name into its transitions matrix' do
        get :summary, params: { project_id: project.id }

        first = rows.first.css('td.name a').first
        expect(first.text).to eq(role.name)
        expect(first['href']).to eq(project_workflow_transitions_path(project, role_id: role.id,
                                                                               tracker_id: tracker.id))
      end

      it 'offers no action to take over, empty or give back a workflow, which the matrix head offers' do
        give_own_workflow(project, tracker, role)

        get :summary, params: { project_id: project.id }

        expect(response.body).not_to include('project-workflow-scope-actions')
        expect(response.body).not_to include(ERB::Util.html_escape(I18n.t(:button_project_workflow_enable_copy)))
        expect(response.body).not_to include(ERB::Util.html_escape(I18n.t(:button_project_workflow_inherit)))
      end

      it 'shows the rule count as text beside an own workflow, and no number for one that inherits' do
        give_own_workflow(project, tracker, role)
        WorkflowTransition.create!(tracker_id: tracker.id, role_id: role.id, project_id: project.id,
                                   old_status_id: issue_statuses(:issue_statuses_001).id,
                                   new_status_id: issue_statuses(:issue_statuses_002).id)

        get :summary, params: { project_id: project.id }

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

        get :summary, params: { project_id: project.id }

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

      get :summary, params: { project_id: project.id }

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

      get :summary, params: { project_id: project.id }

      expect(rendered_pairs).to include([tracker.id, roles(:roles_005).id])
    end

    # ...and only for the tracker and rule type it actually has a scope for --
    # the row exists because the scope does, not because the role does.
    it 'do not include a role with no member and no scope anywhere in the project' do
      log_in(2, :view_project_workflow_rules)
      give_own_workflow(project, tracker, roles(:roles_005))

      get :summary, params: { project_id: project.id }

      expect(rendered_pairs.map(&:last).uniq).not_to include(roles(:roles_004).id)
    end

    # Decision A of 2026-08-26, unchanged: the project screen does not offer to
    # give such a role a workflow of its own. The row is there to be undone.
    it 'do not offer to take a new workflow over for such a role' do
      log_in(2, :view_project_workflow_rules, :manage_project_workflow_rules)
      give_own_workflow(project, tracker, roles(:roles_005))

      get :summary, params: { project_id: project.id }

      enable_links = response.body.scan(
        /project_workflow_scopes\?[^"']*role_id=#{roles(:roles_005).id}[^"']*source=copy/
      )
      expect(enable_links).to be_empty
    end

    # G6. The overview rendered on every visit to project settings while it was
    # the tab, so its cost has to be a fixed number of collection queries rather
    # than one per row. F05 added two queries to it -- the scopes of this project, and the roles they name --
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

      get :summary, params: { project_id: project.id }

      expect(response.body).to include(ERB::Util.html_escape(I18n.t(:label_project_workflow_state_own)))
      expect(response.body).to include(ERB::Util.html_escape(I18n.t(:label_project_workflow_state_inherits)))
    end
  end

  describe 'the overview' do
    render_views

    it 'lists the combinations, with a link into each matrix' do
      log_in(2, :view_project_workflow_rules)

      get :summary, params: { project_id: project.id }

      expect(response).to have_http_status(:ok)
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

      get :summary, params: { project_id: project.id }

      expect(response.body).to include('project-workflow-graph-link')
    ensure
      Setting.clear_cache
    end

    it 'offers no link to the drawing once it is switched off' do
      Setting.plugin_redmine_project_workflows = { 'graph_enabled' => '0' }
      log_in(2, :view_project_workflow_rules)

      get :summary, params: { project_id: project.id }

      expect(response).to have_http_status(:ok)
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

      get :summary, params: { project_id: project.id }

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

      get :summary, params: { project_id: project.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('project-workflow-scope-audit')
    end

    # WP6: the second of the comparison's three entry points.
    it 'links to the comparison for a workflow the project owns' do
      log_in(2, :view_project_workflow_rules)
      give_own_workflow(project, tracker, role, ProjectWorkflowScope::TRANSITIONS)

      get :summary, params: { project_id: project.id }

      path = project_workflow_compare_path(project, tracker_id: tracker.id, role_id: role.id,
                                                    rule_type: ProjectWorkflowScope::TRANSITIONS)
      expect(response.body).to include(ERB::Util.html_escape(path))
    end

    it 'does not link to the comparison for a combination the project inherits' do
      log_in(2, :view_project_workflow_rules)

      get :summary, params: { project_id: project.id }

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include('project-workflow-compare-link')
    end

    it 'offers no action to somebody who may only view the workflow' do
      log_in(2, :view_project_workflow_rules)

      get :summary, params: { project_id: project.id }

      expect(response.body).not_to include(ERB::Util.html_escape(I18n.t(:button_project_workflow_enable_copy)))
    end
  end
end
