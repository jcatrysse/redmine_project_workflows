# frozen_string_literal: true

module RedmineProjectWorkflows
  module Services
    # Which projects follow the generic workflow, and which run their own, for a
    # set of trackers and roles -- what an administrator about to change the
    # generic workflow needs to be told (UX-09, UX-21).
    #
    # A project *follows* the generic workflow for a (tracker, role) pair when
    # it is not archived, has issue tracking on and the tracker enabled, and has
    # no scope for that pair and rule type (INV-3: no scope means inherit,
    # nothing else does). Archived projects and projects without issue tracking
    # are left out for the reason ProjectOptions.selectable gives: no issue in
    # one can be edited, so nothing a change writes reaches it.
    #
    # Reads the scope table only, never the workflows table, so there is no
    # project_id predicate to forget (INV-4).
    class GenericFollowers
      # The (project, tracker) pairs that could follow, as a hash of tracker id
      # => project ids, and the triples that answer for themselves for every
      # rule type in +rule_types+. The copy screen hands both to the browser,
      # which works out the count for whatever selection the administrator
      # makes; see project_workflow_copy_followers_data.
      def self.compact(rule_types: ProjectWorkflowScope::RULE_TYPES)
        trackers = enabled_pairs.each_with_object({}) do |(project_id, tracker_id), map|
          (map[tracker_id] ||= []) << project_id
        end
        { trackers: trackers, own: own_triples(nil, nil, rule_types).to_a.sort }
      end

      # The ids of the projects that follow the generic workflow for at least
      # one of these (tracker, role) pairs and rule types.
      def self.following_project_ids(tracker_ids:, role_ids:, rule_types: ProjectWorkflowScope::RULE_TYPES)
        tracker_ids = Array(tracker_ids).map(&:to_i).uniq
        role_ids = Array(role_ids).map(&:to_i).uniq
        return [] if tracker_ids.empty? || role_ids.empty?

        own = own_triples(tracker_ids, role_ids, rule_types)
        enabled_pairs(tracker_ids).filter_map do |project_id, tracker_id|
          project_id if role_ids.any? { |role_id| own.exclude?([project_id, tracker_id, role_id]) }
        end.uniq.sort
      end

      # The ids of the projects that run their own workflow of +rule_type+ for
      # at least one of these pairs, and are therefore not reached by a change
      # to the generic one (INV-5).
      def self.own_project_ids(tracker_ids:, role_ids:, rule_type:)
        tracker_ids = Array(tracker_ids).map(&:to_i).uniq
        role_ids = Array(role_ids).map(&:to_i).uniq
        return [] if tracker_ids.empty? || role_ids.empty?

        ProjectWorkflowScope.joins(:project)
                            .where.not(projects: { status: Project::STATUS_ARCHIVED })
                            .where(tracker_id: tracker_ids, role_id: role_ids, rule_type: rule_type)
                            .distinct.order(:project_id).pluck(:project_id)
      end

      # [project_id, tracker_id] for every project that is not archived and has
      # issue tracking on, and the trackers it has enabled.
      def self.enabled_pairs(tracker_ids = nil)
        relation = Project.where.not(status: Project::STATUS_ARCHIVED).joins(:trackers)
                          .where(id: EnabledModule.where(name: 'issue_tracking').select(:project_id))
        relation = relation.where(trackers: { id: tracker_ids }) if tracker_ids
        relation.pluck(:id, 'trackers.id')
      end
      private_class_method :enabled_pairs

      # The triples with a scope for every one of +rule_types+: a project that
      # owns only its transitions still follows the generic field permissions.
      def self.own_triples(tracker_ids, role_ids, rule_types)
        relation = ProjectWorkflowScope.where(rule_type: rule_types)
        relation = relation.where(tracker_id: tracker_ids) if tracker_ids
        relation = relation.where(role_id: role_ids) if role_ids
        relation.group(:project_id, :tracker_id, :role_id).count
                .select { |_triple, count| count >= rule_types.size }
                .keys.to_set
      end
      private_class_method :own_triples
    end
  end
end
