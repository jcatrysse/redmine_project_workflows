# frozen_string_literal: true

module RedmineProjectWorkflows
  module Patches
    # UX-21 of the 2026-12-16 walk. An administrator who saves the generic
    # workflow on Redmine's own Administration -> Workflow screens is told
    # nothing about the projects it does not reach: a project that runs its own
    # workflow for those trackers and roles is not changed by it (INV-5, a scope
    # replaces). The project side already says so on its comparison screen;
    # this is the other direction -- one line under core's *Successful update*,
    # with how many projects answer for themselves and a link to the inventory
    # filtered on exactly them.
    #
    # An after_action rather than a prepend, for the reason MultiIssueActionsPatch
    # gives: nothing of core's is overridden, so there is no copy for
    # CoreMethodDigest to watch, and core's own update actions run untouched.
    # The flash is still writable after core's redirect, because it is only
    # committed to the session when the request ends.
    module GenericSaveNoticePatch
      MARKER = :@redmine_project_workflows_generic_save_notice
      ACTIONS = {
        update: ProjectWorkflowScope::TRANSITIONS,
        update_permissions: ProjectWorkflowScope::PERMISSIONS
      }.freeze

      def self.apply!
        return self if WorkflowsController.instance_variable_get(MARKER)

        WorkflowsController.after_action(only: ACTIONS.keys) do |controller|
          RedmineProjectWorkflows::Patches::GenericSaveNoticePatch.report(controller)
        end
        WorkflowsController.instance_variable_set(MARKER, true)
        self
      end

      def self.attached?(controller)
        controller.instance_variable_get(MARKER) ? true : false
      end

      # Only after a save core reported as done: core sets its notice exactly
      # when it wrote something.
      def self.report(controller)
        rule_type = ACTIONS[controller.action_name.to_sym]
        trackers = controller.instance_variable_get(:@trackers)
        roles = controller.instance_variable_get(:@roles)
        return if rule_type.nil? || trackers.blank? || roles.blank? || controller.flash[:notice].blank?

        ids = Services::GenericFollowers.own_project_ids(tracker_ids: trackers.map(&:id), role_ids: roles.map(&:id),
                                                         rule_type: rule_type)
        return if ids.empty?

        controller.flash[:warning] = message(controller, rule_type, ids.size, trackers, roles)
      end

      # Built from locale keys and route helpers only -- no request value and no
      # name reaches it -- because core's render_flash_messages marks a flash
      # html_safe.
      def self.message(controller, rule_type, count, trackers, roles)
        view = controller.view_context
        link = view.link_to(::I18n.t(:label_project_workflow_inventory),
                            view.project_workflow_inventories_path(tracker_id: trackers.map(&:id),
                                                                   role_id: roles.map(&:id),
                                                                   rule_type: rule_type, deviations_only: '1'))
        text = ERB::Util.html_escape(::I18n.t(:"notice_project_workflow_generic_not_reached_#{rule_type}",
                                              count: count))
        "#{text} #{link}"
      end
    end
  end
end
