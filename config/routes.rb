# frozen_string_literal: true

# The workflow matrices themselves stay on Redmine's own routes; the plugin only
# adds the three scope actions (INV-3). They sit on their own path rather than
# under /workflows so that nothing here can shadow a core route -- plugin routes
# are drawn after core's.
post   'project_workflow_scopes',       to: 'project_workflow_scopes#create', as: 'project_workflow_scopes'
delete 'project_workflow_scopes',       to: 'project_workflow_scopes#destroy'
post   'project_workflow_scopes/clear', to: 'project_workflow_scopes#clear', as: 'clear_project_workflow_scopes'

# The inventory: a read-only view across every project's workflow decisions.
# On its own path for the same reason as the scope actions above.
get 'project_workflow_inventories', to: 'project_workflow_inventories#index',
                                    as: 'project_workflow_inventories'

# The project's own workflow screens (WP4). The project is named by the path and
# by nothing else, so no request parameter can widen what an action reaches
# (INV-7): every action here authorizes against params[:project_id] and writes
# to that one project.
#
# The names are deliberately singular where the administration routes above are
# plural -- project_workflow_scope_path is this project's scope, while
# project_workflow_scopes_path is the administration action over a selection.
get    'projects/:project_id/workflow/transitions',   to: 'project_workflows#transitions',
                                                      as: 'project_workflow_transitions'
patch  'projects/:project_id/workflow/transitions',   to: 'project_workflows#update_transitions'
get    'projects/:project_id/workflow/permissions',   to: 'project_workflows#permissions',
                                                      as: 'project_workflow_permissions'
patch  'projects/:project_id/workflow/permissions',   to: 'project_workflows#update_permissions'
get    'projects/:project_id/workflow/compare',       to: 'project_workflows#compare',
                                                      as: 'project_workflow_compare'
# The per-tracker overview that used to be the settings tab itself. Since the tab
# opens the edit screen, as core's Administration -> Workflow does (Jan,
# 2026-12-18), the overview needs an address of its own to be linked to.
get    'projects/:project_id/workflow/summary',       to: 'project_workflows#summary',
                                                      as: 'project_workflow_summary'
# The whole workflow as a drawing (WP9). Behind view_project_workflow_rules like every
# other action on this controller; the role selection travels as role_id[] and is
# intersected with the roles the project offers before anything reads it.
get    'projects/:project_id/workflow/graph',         to: 'project_workflows#graph',
                                                      as: 'project_workflow_graph'
post   'projects/:project_id/workflow/scope',         to: 'project_workflows#enable',
                                                      as: 'project_workflow_scope'
delete 'projects/:project_id/workflow/scope',         to: 'project_workflows#inherit'
post   'projects/:project_id/workflow/scope/clear',   to: 'project_workflows#clear',
                                                      as: 'clear_project_workflow_scope'

# The workflow panel on the issue form (WP8). Read-only, and authorized by the
# issue rather than by a permission of its own: a saved issue through
# Issue.visible, and the new-issue form through the project plus add_issues.
#
# Two paths to one action, because the two carry their scope differently: with an
# issue the project is the issue's and no parameter is consulted for it, and
# without one the project is named by the path. Neither can be widened by a
# request parameter (INV-7).
get 'issues/:issue_id/workflow_map',    to: 'project_workflow_maps#show',
                                        as: 'issue_workflow_map'
get 'projects/:project_id/workflow_map', to: 'project_workflow_maps#show',
                                         as: 'project_workflow_map'

# The diagnostics page (WP11, ADR-002). Administrator-only and read-only: what
# this Redmine is, and whether what the plugin copied out of it still matches.
# On its own path for the same reason as the administration routes above --
# plugin routes are drawn after core's, and nothing here may shadow one.
get 'project_workflow_diagnostics', to: 'project_workflow_diagnostics#show',
                                    as: 'project_workflow_diagnostics'

# The plugin's own administration area (WP12, ADR-003): everything about
# projects that used to be bolted onto Redmine's workflow screens through Deface
# overrides and a patch replacing six core actions. Core's screens keep doing
# exactly what core does, for the generic workflow.
#
# Administrator-only, in the controller. On their own path for the same reason
# as everything above -- plugin routes are drawn after core's, and nothing here
# may shadow one.
#
# The verbs and the action names are core's, so that a reader who knows
# Redmine's own workflow routes knows these: a GET names a screen, and the PATCH
# that saves it has a path of its own rather than sharing the screen's.
get   'project_workflow_rules',                    to: 'project_workflow_rules#index',
                                                   as: 'project_workflow_rules'
get   'project_workflow_rules/edit',               to: 'project_workflow_rules#edit',
                                                   as: 'edit_project_workflow_rules'
patch 'project_workflow_rules/update',             to: 'project_workflow_rules#update',
                                                   as: 'update_project_workflow_rules'
get   'project_workflow_rules/permissions',        to: 'project_workflow_rules#permissions',
                                                   as: 'permissions_project_workflow_rules'
patch 'project_workflow_rules/update_permissions', to: 'project_workflow_rules#update_permissions',
                                                   as: 'update_permissions_project_workflow_rules'
# The generic workflow as a drawing (Jan, 2026-12-18): a project's drawing is
# on the project's own path, and the generic workflow has no project.
get   'project_workflow_rules/graph',              to: 'project_workflow_rules#graph',
                                                   as: 'graph_project_workflow_rules'
get   'project_workflow_rules/copy',               to: 'project_workflow_rules#copy',
                                                   as: 'copy_project_workflow_rules'
post  'project_workflow_rules/duplicate',          to: 'project_workflow_rules#duplicate',
                                                   as: 'duplicate_project_workflow_rules'
