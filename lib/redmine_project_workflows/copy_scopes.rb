# frozen_string_literal: true

module RedmineProjectWorkflows
  # What the copy screen does to the scope table, and what it says afterwards.
  #
  # The four methods #duplicate alone needs. Not under +Patches+ since ADR-003,
  # for the reason WorkflowSelection gives: this is the plugin's own controller
  # code and it is mixed into the plugin's own controller. The hard rule is
  # unchanged -- everything here is private, because every public instance method
  # of a controller is an action and would be routable.
  module CopyScopes
    private

    # Every scope row this copy could touch, locked before the first rule is
    # written. See ScopeWriter.lock_scopes_for_copy for what goes wrong
    # without it (finding F01); this method's own job is only to work out the
    # target combinations without consulting either table, which is what makes
    # the lock takeable this early.
    #
    # The pairs come from the same method copy_for_project uses, so the lock
    # cannot cover a different set from the write. A target of 'global' is nil
    # here and contributes nothing: the generic workflow has no scope.
    #
    # It is not unlocked, though, and since WP13 it is not this method's
    # business either. A copy into the generic workflow takes the plugin's own
    # coordination row (audit finding F07), and it takes it in
    # WorkflowRule.copy_for_project -- beside the write, where Redmine's *own*
    # copy screen reaches it too. Taking it here as well would cover one of the
    # two screens twice and the other not at all.
    def lock_scopes_for_copy(source_project_id, target_project_ids)
      combinations = target_project_ids.compact.flat_map do |target_project_id|
        copy_pairs, = WorkflowRule.copy_pairs_for_project(
          resolved_copy_source(source_project_id, target_project_id),
          target_project_id, @source_tracker, @source_role, @target_trackers, @target_roles
        )
        RedmineProjectWorkflows::Services::ScopeCombinations.for_project(target_project_id, copy_pairs)
      end
      RedmineProjectWorkflows::Services::ScopeWriter.lock_scopes_for_copy(combinations: combinations)
    end

    def record_scopes_for_copy(combinations)
      RedmineProjectWorkflows::Services::ScopeWriter.ensure_scopes_for_copy(
        combinations: combinations,
        user: User.current
      )
    end

    # Which workflow a copy reads from, per target project. 'any' means each
    # target project's own; blank or 'global' mean the generic one; anything
    # else is the project the form named.
    def resolved_copy_source(source_project_id, target_project_id)
      return target_project_id if source_project_id == 'any'
      return nil if source_project_id.blank? || source_project_id == 'global'

      source_project_id
    end

    # What the copy did, in words an administrator can check against what they
    # meant (UX-09): which workflow, tracker and role it read, which workflows,
    # trackers and roles it wrote, and how many rules it wrote. "Successful
    # update" said none of that, on the one screen whose every write first
    # deletes what the target had.
    #
    # Including the part nobody asked for: a combination it left with an own
    # *empty* workflow. See ScopeCombinations.own_empty_count -- reported rather
    # than refused, because the copy is also how somebody deliberately empties a
    # project (finding F03).
    def report_copy(combinations, written, source_project_id)
      flash[:notice] = l(:notice_project_workflow_copied,
                         count: copied_rule_count(written),
                         source: copy_source_description(source_project_id),
                         target: copy_target_description(written.map(&:first)))
      emptied = RedmineProjectWorkflows::Services::ScopeCombinations.own_empty_count(combinations)
      flash[:warning] = l(:notice_project_workflow_copy_left_empty, count: emptied) if emptied.positive?
    end

    # The rules now under the pairs the copy wrote, per target workflow. One
    # grouped query per target, each with its own project_id predicate -- nil
    # for the generic workflow (INV-4). A pair the copy skipped because it was
    # its own source is not counted: nothing was written there.
    def copied_rule_count(written)
      written.sum do |target_project_id, pairs|
        next 0 if pairs.blank?

        counts = WorkflowRule.where(project_id: target_project_id,
                                    tracker_id: pairs.map { |tracker, _| tracker.id }.uniq,
                                    role_id: pairs.map { |_, role| role.id }.uniq)
                             .group(:tracker_id, :role_id).count
        pairs.sum { |tracker, role| counts.fetch([tracker.id, role.id], 0) }
      end
    end

    def copy_source_description(source_project_id)
      workflow =
        if source_project_id == 'any'
          l(:label_project_workflow_copy_each_own)
        else
          copy_workflow_name(resolved_copy_source(source_project_id, nil))
        end
      l(:label_project_workflow_copy_part, workflow: workflow,
                                           trackers: @source_tracker&.name || l(:label_copy_same_as_target),
                                           roles: @source_role&.name || l(:label_copy_same_as_target))
    end

    def copy_target_description(target_project_ids)
      l(:label_project_workflow_copy_part, workflow: target_project_ids.map { |id| copy_workflow_name(id) }.join(', '),
                                           trackers: @target_trackers.map(&:name).join(', '),
                                           roles: @target_roles.map(&:name).join(', '))
    end

    def copy_workflow_name(project_id)
      return l(:label_project_workflow_generic_workflow) if project_id.nil?

      l(:label_project_workflow_of_project, project: Project.find_by(id: project_id)&.name || project_id)
    end
  end
end
