# frozen_string_literal: true

require_relative '../spec_helper'

# Which projects a change to the generic workflow reaches (UX-09, UX-21). The
# copy screen's confirmation runs the same rule in the browser; this pins the
# rule itself, and dev/check-copy-js.mjs pins the script against it.
describe RedmineProjectWorkflows::Services::GenericFollowers do
  fixtures :projects, :trackers, :projects_trackers, :roles, :enabled_modules

  let(:tracker) { trackers(:trackers_001) }
  let(:role) { roles(:roles_001) }
  let(:other_role) { roles(:roles_002) }
  let(:project) { projects(:projects_001) }

  def own(project, rule_types = ProjectWorkflowScope::RULE_TYPES)
    rule_types.each do |rule_type|
      ProjectWorkflowScope.create!(project: project, tracker: tracker, role: role, rule_type: rule_type)
    end
  end

  def with_tracker
    Project.where.not(status: Project::STATUS_ARCHIVED).joins(:trackers)
           .where(trackers: { id: tracker.id })
           .where(id: EnabledModule.where(name: 'issue_tracking').select(:project_id))
           .distinct.order(:id).pluck(:id)
  end

  it 'counts every unarchived project with the tracker when nobody answers for itself' do
    expect(described_class.following_project_ids(tracker_ids: [tracker.id], role_ids: [role.id]))
      .to eq(with_tracker)
    expect(with_tracker).not_to be_empty
  end

  it 'leaves out a project that runs its own workflow of both kinds for the pair' do
    own(project)

    expect(described_class.following_project_ids(tracker_ids: [tracker.id], role_ids: [role.id]))
      .to eq(with_tracker - [project.id])
  end

  it 'keeps a project that owns its transitions only: it still follows the generic field permissions' do
    own(project, [ProjectWorkflowScope::TRANSITIONS])

    expect(described_class.following_project_ids(tracker_ids: [tracker.id], role_ids: [role.id]))
      .to include(project.id)
  end

  it 'keeps a project that owns one chosen role but follows for another' do
    own(project)

    expect(described_class.following_project_ids(tracker_ids: [tracker.id], role_ids: [role.id, other_role.id]))
      .to include(project.id)
  end

  it 'leaves out archived projects, which no issue edit can reach' do
    project.update!(status: Project::STATUS_ARCHIVED)

    expect(described_class.following_project_ids(tracker_ids: [tracker.id], role_ids: [role.id]))
      .not_to include(project.id)
  end

  # Found on the walk of the fix: the copy screen counted a project with issue
  # tracking switched off, where no issue can be edited.
  it 'leaves out a project with issue tracking off' do
    project.enabled_module_names = project.enabled_module_names - ['issue_tracking']

    expect(described_class.following_project_ids(tracker_ids: [tracker.id], role_ids: [role.id]))
      .not_to include(project.id)
  end

  it 'answers nothing for an empty selection' do
    expect(described_class.following_project_ids(tracker_ids: [], role_ids: [role.id])).to eq([])
  end

  it 'gives the browser the same rule in two short lists' do
    own(project)

    data = described_class.compact
    expect(data[:trackers][tracker.id]).to match_array(with_tracker)
    expect(data[:own]).to include([project.id, tracker.id, role.id])
  end

  it 'names the projects running their own workflow of one kind, which a generic change does not reach' do
    own(project, [ProjectWorkflowScope::PERMISSIONS])

    expect(described_class.own_project_ids(tracker_ids: [tracker.id], role_ids: [role.id],
                                           rule_type: ProjectWorkflowScope::PERMISSIONS)).to eq([project.id])
    expect(described_class.own_project_ids(tracker_ids: [tracker.id], role_ids: [role.id],
                                           rule_type: ProjectWorkflowScope::TRANSITIONS)).to eq([])
  end
end
