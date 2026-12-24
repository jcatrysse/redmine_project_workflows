# frozen_string_literal: true

module RedmineProjectWorkflows
  module Patches
    # Opens the project settings page for a user who sees the workflow tab there.
    #
    # The permissions do not map projects#settings themselves. Redmine asks per
    # *action* whether a closed project allows it, and one read permission that
    # maps the action answers yes for every role: whoever may edit the project
    # then got a Settings page without a single tab.
    module UserPatch
      def allowed_to?(action, context, options = {}, &)
        super || (context.is_a?(Project) && action.is_a?(Hash) &&
                  action[:controller] == 'projects' && action[:action] == 'settings' &&
                  allowed_to?(ProjectsHelperPatch::TAB_ACTION, context, options, &))
      end
    end
  end
end
