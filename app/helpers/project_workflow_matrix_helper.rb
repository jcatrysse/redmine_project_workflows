# frozen_string_literal: true

# The cells of a workflow matrix, and the panel above it.
#
# These are the plugin's versions of two of Redmine's own cell helpers --
# +transition_tag+ and +field_permission_tag+ -- plus three helpers of the
# plugin's own. They are here rather than in a module under +Patches+ because
# since ADR-003 nothing of the plugin is mixed into core's +WorkflowsHelper+:
# the screens that need these cells are the plugin's own, and they reach the
# module through +helper+ in the ordinary way.
#
# Core's workflow controller reaches it that way too, through
# {RedmineProjectWorkflows::Patches::WorkflowsControllerHelperPatch} -- beside
# +WorkflowsHelper+, never inside it. Core's own +workflows/_form+ carries the
# row and column actions of WP5, which are one of the plugin's two surviving
# overrides there, and those call +project_workflow_bulk_actions+.
#
# **Still a copy of core, and still watched as one.** Both cell helpers
# reimplement a body core owns, so
# {RedmineProjectWorkflows::Services::CoreMethodDigest::TARGETS} carries an entry
# for this module against +WorkflowsHelper+ and the drift gate reports it exactly
# as it reports a prepended patch. Moving a copy out of +Patches+ must not move
# it out of the gate (INV-9's sibling reasoning: an unwatched copy is silent).
#
# Named explicitly by every controller that renders these views. Rails'
# include_all_helpers is built from the host application's helper paths and does
# not reach a plugin's app/helpers.
module ProjectWorkflowMatrixHelper
  include RedmineProjectWorkflows::VersionHelper
  # The row and column actions of WP5, which need to agree with the cells about
  # how many workflows one cell stands for -- see #workflow_permissions_matrix_size.
  include RedmineProjectWorkflows::BulkActionsHelper

  # Core's own body, with the matrix size asked of the plugin rather than
  # computed as @roles.size * @trackers.size: a selection here covers projects
  # as well, so a cell can stand for more workflows than core can count.
  def field_permission_tag(permissions, status, field, roles)
    name = field.is_a?(CustomField) ? field.id.to_s : field
    options = [['', ''], [l(:label_readonly), 'readonly']]
    options << [l(:label_required), 'required'] unless field_required?(field)
    html_options = {}

    if (perm = permissions[status.id][name])
      if perm.uniq.size > 1 || perm.size < workflow_permissions_matrix_size
        options << [l(:label_no_change_option), 'no_change']
        selected = 'no_change'
      else
        selected = perm.first
      end
    end

    hidden = field.is_a?(CustomField) &&
             !field.visible? &&
             !roles.detect { |role| role.custom_fields.to_a.include?(field) }

    if hidden
      options[0][0] = l(:label_hidden)
      selected = ''
      html_options[:disabled] = true
    end

    select_tag("permissions[#{status.id}][#{name}]", options_for_select(options, selected), html_options)
  end

  # The project selector above the administration matrices and the summary.
  #
  # Core draws the tracker and role selectors with
  # +WorkflowsHelper#options_for_workflow_select+, and this is the third of the
  # three, drawn to match: an "All" option first, a plain select until more than
  # one thing is chosen and a multiple one after that, and core's own
  # +.expandable+ class so that the toggle beside it works.
  #
  # It cannot *be* core's helper. That one builds its options out of records with
  # +#id+ and +#name+, and the generic workflow is neither a record nor a
  # project -- which is why the plugin used to prepend a normalising wrapper onto
  # +WorkflowsHelper+, and why that wrapper became finding F01 of the 2026-08-28
  # audit: a neighbouring plugin's +alias_method+ chain copies a prepended method
  # and loses its +super+, and both plugins' workflow screens raise. Drawing our
  # own selector on our own screen is what ADR-003 trades that hazard for.
  #
  # 'all' is a value, never an expansion. Putting every project id in the control
  # would put them all in the query string of the redirect after Save and of
  # every scope-action link on the page that came back -- about 11 KB on an
  # installation with 500 projects, which nginx answers with a 414 at its default
  # header buffer (finding F01).
  def project_workflow_project_select_tag(name = 'project_id[]', options = {})
    values = project_workflow_selected_values
    multiple = values.size > 1
    all_options = { value: 'all', selected: @all_selected.present? }
    all_options[:style] = 'display:none;' if multiple
    choices = [[l(:label_project_workflows_global), 'global']] +
              Array(@projects).map { |project| [project.name, project.id.to_s] }

    select_tag(name,
               content_tag('option', l(:label_all), all_options) + options_for_select(choices, values),
               { multiple: multiple }.merge(options))
  end

  # The project selection as it travels in a link or a hidden field, straight
  # from the request.
  #
  # 'all' is carried verbatim and never expanded (finding F01). Expanding it here
  # put every project id in the redirect after Save and in all four scope-action
  # links on the page that came back: roughly 11 KB of query string on an
  # installation with 500 projects, which nginx rejects with a 414 at its default
  # 8 KB header buffer. The controller expands it server-side already.
  #
  # An empty selection is the generic workflow, said explicitly rather than left
  # to a default further down: the hidden fields are the only thing carrying the
  # selection from the selector's form into the save, and a save that carried
  # nothing would silently mean something else than the screen showed.
  def project_workflow_selection_values
    values = Array(params[:project_id]).reject(&:blank?).presence || ['global']
    values.include?('all') ? ['all'] : values
  end

  # The state of the current selection, as text. Three states have to stay
  # tellable apart (INV-3), and "own empty workflow" is a valid, deliberate
  # configuration -- so it is named in words rather than marked as a
  # problem. No colour, and no markup Redmine does not already use.
  def project_workflow_scope_state_tag(state)
    text =
      case state.state
      when :inherits then l(:label_project_workflow_state_inherits)
      when :own then l(:label_project_workflow_state_own)
      when :own_empty then l(:label_project_workflow_state_own_empty)
      else
        # A mixed selection names only the states it actually contains --
        # "0 own empty workflows" is noise, not information.
        {
          label_project_workflow_count_own: state.own,
          label_project_workflow_count_own_empty: state.own_empty,
          label_project_workflow_count_inherits: state.inheriting
        }.reject { |_key, count| count.zero? }
         .map { |key, count| l(key, count: count) }.join(', ')
      end
    content_tag(:span, text, class: "project-workflow-scope-state #{state.state}")
  end

  # One cell of the summary grid. Core builds the link with a bare
  # {:action => 'edit', :role_id => ..., :tracker_id => ...}, which carries
  # no project; on the plugin's own summary the project selection is the whole
  # point of the page, so it travels with the link. The selection is nil when it
  # is the default -- the generic workflow alone -- and the URL then names no
  # project at all.
  def project_workflow_summary_count_link(count, tracker, role, selection)
    url = { action: 'edit', role_id: role, tracker_id: tracker }
    url[:project_id] = selection if selection.present?

    link_to(project_workflows_summary_count_body(count), url,
            title: l(:button_edit),
            class: project_workflows_summary_count_class(count))
  end

  # Core's own body, with two changes: the matrix size (see #field_permission_tag)
  # and the classes on the mixed-value <select>.
  def transition_tag(transition_count, old_status, new_status, name)
    tag_name = "transitions[#{old_status.try(:id) || 0}][#{new_status.id}][#{name}]"
    if old_status == new_status
      check_box_tag(tag_name, '1', true,
                    { :disabled => true,
                      :class => "old-status-#{old_status.try(:id) || 0} new-status-#{new_status.id}" })
    elsif transition_count.zero? || transition_count == workflow_permissions_matrix_size
      hidden_field_tag(tag_name, '0', :id => nil) +
        check_box_tag(tag_name, '1', transition_count != 0,
                      :class => "old-status-#{old_status.try(:id) || 0} new-status-#{new_status.id}")
    else
      # The same classes as a checkbox cell (claude F06). Core's own toggle
      # cannot reach a select whatever it is called -- it selects on
      # input[type=checkbox] -- but the plugin's row and column actions
      # select on the class alone, so one selector reaches both kinds of
      # cell and the mixed ones stop being the cells bulk editing skips.
      select_tag(
        tag_name,
        options_for_select(
          [
            [l(:general_text_Yes), '1'],
            [l(:general_text_No), '0'],
            [l(:label_no_change_option), 'no_change']
          ],
          'no_change'
        ),
        :class => "old-status-#{old_status.try(:id) || 0} new-status-#{new_status.id}"
      )
    end
  end

  # What one project's own screens accept of the administration selection;
  # see #project_workflow_admin_project_target.
  ProjectLinkTarget = Struct.new(:project, :tracker, :tracker_enabled, :roles, :left_out, keyword_init: true)

  private

  # What the selector shows as chosen, in the order the option list is built.
  # 'all' stands for itself and for nothing else -- see the caller.
  def project_workflow_selected_values
    return ['all'] if @all_selected.present?

    values = Array(@selected_projects).map { |project| project.id.to_s }
    values.unshift('global') if @global_selected
    values
  end

  # How many workflows one cell of the matrix stands for. Core computes
  # @roles.size * @trackers.size; the plugin adds the scopes the selection
  # covers. Kept under core's name because that is what core's own
  # workflows/_form partial asks for -- the plugin renders it unchanged -- and
  # answered by the module that also renders the row and column actions, so the
  # two can never disagree about the size of a cell.
  def workflow_permissions_matrix_size
    project_workflow_selection_size
  end

  # What the copy screen's confirmation needs to name the projects a copy into
  # the generic workflow reaches (UX-09): which projects have each tracker, and
  # which combinations answer for themselves. The count depends on the trackers
  # and roles the administrator picks, so _copy_script works it out in the
  # browser. Two short lists rather than one per combination, so the page stays
  # small on a large installation.
  def project_workflow_copy_confirm_data
    {
      project_workflow_followers: RedmineProjectWorkflows::Services::GenericFollowers.compact.to_json,
      # Left uninterpolated on purpose: the script fills in %{count}.
      project_workflow_copy_confirm: l(:text_project_workflow_copy_generic_confirm)
    }
  end

  # The heading and browser title of an administration matrix (UX-06, UX-11):
  # the area, the workflow the selection names when it names one, and the
  # matrix -- `Project workflows » Beta » Status transitions`. A selection of
  # several workflows is described by the selector right below.
  #
  # Before a role and a tracker are chosen the screen is the area's start, and
  # its heading is the area alone, as core's own Workflow screen is headed.
  def project_workflow_matrix_title(matrix_label)
    return title(l(:label_project_workflow_rules)) unless @trackers && @roles

    crumbs = [[l(:label_project_workflow_rules), edit_project_workflow_rules_path]]
    name = project_workflow_selection_name
    crumbs << name if name
    title(*crumbs, matrix_label)
  end

  # Option A of 2026-12-18 (Jan): with one tracker and exactly one workflow
  # selected -- the generic one, or one project's -- the Diagram and Compare
  # links the project's own matrix carries. Compare only for a project with its
  # own workflow and one role, because there is nothing to compare otherwise; a
  # selection of several workflows gets neither (DECISIONS: measured too heavy
  # to stack).
  def project_workflow_admin_workflow_links(rule_type)
    return [] unless @trackers && @roles && @trackers.one?
    return project_workflow_generic_graph_links(@trackers.first) if project_workflow_admin_generic_only?

    target = project_workflow_admin_project_target
    return [] unless target

    project_workflow_project_links(target, rule_type)
  end

  def project_workflow_admin_generic_only?
    @global_selected && !@all_selected && Array(@selected_projects).empty?
  end

  def project_workflow_generic_graph_links(tracker)
    return [] unless RedmineProjectWorkflows::Services::GraphBudget.enabled?

    [project_workflows_icon_link('workflows', l(:label_project_workflow_graph),
                                 graph_project_workflow_rules_path(tracker_id: [tracker.id],
                                                                   role_id: @roles.map(&:id)))]
  end

  # What the selection may name on one project's own screens. This screen
  # selects from every role and tracker of the installation (`all` included);
  # the project screens accept only what the project offers and answer 404 for
  # anything else (F05), so a link is built from the intersection and never from
  # the selection itself. A link that leads to an error page is worse than none
  # (2026-12-19: Role = all linked a diagram naming roles without a member).
  def project_workflow_admin_project_target
    return @project_workflow_admin_project_target if defined?(@project_workflow_admin_project_target)

    @project_workflow_admin_project_target = build_project_workflow_admin_project_target
  end

  def build_project_workflow_admin_project_target
    projects = Array(@selected_projects)
    return nil unless @trackers && @roles && @trackers.one? && !@global_selected && projects.one?

    project = projects.first
    options = RedmineProjectWorkflows::Services::ProjectOptions
    tracker = @trackers.first
    enabled = options.trackers(project).include?(tracker)
    offered = enabled ? options.visible_roles(project).to_set(&:id) : Set.new
    roles, left_out = @roles.partition { |role| offered.include?(role.id) }
    ProjectLinkTarget.new(project: project, tracker: tracker, tracker_enabled: enabled,
                          roles: roles, left_out: left_out)
  end

  # The links are only as good as the screens they open: those authorize against
  # the project, and an archived project or one without issue tracking answers
  # 403 even to an administrator, so a link is offered only where the action is.
  def project_workflow_project_links(target, rule_type)
    return [] unless target.tracker_enabled && target.roles.any?

    project = target.project
    links = []
    if project_workflow_graph_offered?(project)
      links << project_workflows_icon_link('workflows', l(:label_project_workflow_graph),
                                           project_workflow_graph_path(project, tracker_id: target.tracker.id,
                                                                                role_id: target.roles.map(&:id)))
    end
    links << project_workflow_admin_compare_link(target, rule_type) if project_workflow_admin_compare?(target)
    links
  end

  def project_workflow_admin_compare?(target)
    state = @project_workflow_scope_state
    target.roles.one? && @roles.one? && state && state.state != :inherits &&
      User.current.allowed_to?({ controller: 'project_workflows', action: 'compare' }, target.project)
  end

  def project_workflow_admin_compare_link(target, rule_type)
    project_workflows_icon_link('history', l(:label_project_workflow_compare),
                                project_workflow_compare_path(target.project, tracker_id: target.tracker.id,
                                                                              role_id: target.roles.first.id,
                                                                              rule_type: rule_type))
  end

  # Why a link the screen would otherwise offer is missing or narrower than the
  # selection: said beside the selection that caused it, because the page the
  # link opens cannot know what was selected here.
  def project_workflow_admin_link_note
    target = project_workflow_admin_project_target
    text = target && project_workflow_admin_link_note_text(target)
    return unless text

    content_tag(:p, content_tag(:em, text), class: 'project-workflow-admin-link-note')
  end

  def project_workflow_admin_link_note_text(target)
    names = { project: target.project.name, tracker: target.tracker.name }
    return l(:text_project_workflow_admin_links_tracker_not_enabled, **names) unless target.tracker_enabled
    return nil unless project_workflow_graph_offered?(target.project)
    return l(:text_project_workflow_admin_links_no_roles, **names) if target.roles.empty?
    return nil if target.left_out.empty?

    l(:text_project_workflow_admin_links_roles_left_out, **names, roles: target.left_out.map(&:name).to_sentence)
  end

  # The one workflow the selection names, or nil for several.
  def project_workflow_selection_name
    return nil if @all_selected.present?

    projects = Array(@selected_projects)
    return l(:label_project_workflows_global) if projects.empty?

    projects.first.name if projects.one? && !@global_selected
  end
end
