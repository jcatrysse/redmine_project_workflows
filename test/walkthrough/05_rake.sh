#!/usr/bin/env bash
# Walk 5: the rake tasks an administrator runs, judged by their output. Runs
# against REDMINE_DIR in RAILS_ENV (default development) and writes each
# transcript to $WT_OUT/rake-<install>-<n>-<name>.txt.
#
# DESTRUCTIVE on that database: it runs the uninstall task and migrates the
# plugin back up afterwards, then restores the backup. Never point it at
# production. Run seed.rb again afterwards (run.sh does that first anyway).
set -uo pipefail
: "${REDMINE_DIR:?set REDMINE_DIR to the Redmine root}"
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
out="${WT_OUT:-$root/docs/audit/ux-2026-12-16}"
case "$out" in /*) ;; *) out="$root/$out" ;; esac
install="${WT_INSTALL:-standalone}"
export RAILS_ENV="${RAILS_ENV:-development}"
tmp="$(mktemp -d)"
backup="$tmp/project-workflows.json"
n=0
run() {
  local name=$1; shift
  n=$((n + 1))
  local file
  file="$out/rake-$install-$(printf '%02d' $n)-$name.txt"
  { echo "\$ $*"; (cd "$REDMINE_DIR" && "$@" 2>&1 | sed -e "s#$tmp#/tmp/wt#g" -e "s#$REDMINE_DIR#<redmine>#g"); echo "[exit ${PIPESTATUS[0]}]"; } > "$file"
  echo "== $name"; cat "$file"
}

run list            bundle exec rake -T redmine_project_workflows
run install         bundle exec rake redmine:plugins:migrate NAME=redmine_project_workflows
run backup-no-file  bundle exec rake redmine_project_workflows:backup
run backup          bundle exec rake redmine_project_workflows:backup FILE="$backup"
run backup-again    bundle exec rake redmine_project_workflows:backup FILE="$backup"
run restore-same    bundle exec rake redmine_project_workflows:restore FILE="$backup"
run dedup           bundle exec rake redmine_project_workflows:deduplicate_workflow_rules
run uninstall-no-confirm bundle exec rake redmine_project_workflows:uninstall FILE="$tmp/u.json"
run uninstall-no-file bundle exec rake redmine_project_workflows:uninstall CONFIRM=yes
run uninstall       bundle exec rake redmine_project_workflows:uninstall FILE="$tmp/u.json" CONFIRM=yes
run reinstall       bundle exec rake redmine:plugins:migrate NAME=redmine_project_workflows
run restore         bundle exec rake redmine_project_workflows:restore FILE="$tmp/u.json"
rm -rf "$tmp"
