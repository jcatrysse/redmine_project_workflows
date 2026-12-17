# frozen_string_literal: true

namespace :redmine_project_workflows do
  desc 'Delete exact duplicate rows an older version of this plugin left in the workflows table; safe to run any time'
  task deduplicate_workflow_rules: :environment do
    deleted = WorkflowRule.delete_duplicate_rules!
    puts "redmine_project_workflows: deleted #{deleted} duplicate workflow #{'row'.pluralize(deleted)}"
  end

  desc 'Write every project workflow to FILE (JSON). FORCE=1 overwrites an existing file'
  task backup: :environment do
    RedmineProjectWorkflows::Tasks.backup
  end

  desc 'Restore project workflows from FILE. OVERWRITE=1 replaces workflows a project already has'
  task restore: :environment do
    path = RedmineProjectWorkflows::Tasks.required_file
    document = RedmineProjectWorkflows::Tasks.plainly { RedmineProjectWorkflows::Services::WorkflowBackup.read(path) }
    puts "redmine_project_workflows: restoring from #{path}"
    RedmineProjectWorkflows::Tasks.restore(document)
  end

  desc 'Back up, then reverse every migration. FILE= where to write it, CONFIRM=yes to go ahead'
  task uninstall: :environment do
    RedmineProjectWorkflows::Tasks.uninstall
  end
end
