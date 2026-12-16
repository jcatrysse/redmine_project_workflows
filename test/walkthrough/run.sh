#!/usr/bin/env bash
# Seeds the walkthrough data and runs every walk, in order, against one Redmine.
#   REDMINE_DIR   the Redmine root the server runs from (for the seed)
#   WT_URL        its address (default http://127.0.0.1:3000)
#   WT_INSTALL    a label for the file names: standalone or combined
#   WT_BROWSER    chromium or firefox; WT_WIDTH 1366, 1024 or 400
# Each walk writes screenshots and a JSON log to WT_OUT (default
# docs/audit/ux-2026-12-16). Walks 02 and 03 depend on the seed; 03 on 02.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
: "${REDMINE_DIR:?set REDMINE_DIR to the Redmine root}"
(cd "$REDMINE_DIR" && bundle exec rails runner "$here/seed.rb")
cd "$root"
for w in "${@:-01_admin 02_project 03_effect 04_admin_edits 07_diagram}"; do
  for f in $w; do
    echo "== $f (${WT_INSTALL:-standalone}, ${WT_BROWSER:-chromium}, ${WT_WIDTH:-1366})"
    if [ -f "$here/$f.mjs" ]; then node "$here/$f.mjs"
    elif [ -f "$here/$f.sh" ]; then "$here/$f.sh"
    fi
  done
done
