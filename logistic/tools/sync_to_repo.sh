#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# sync_to_repo.sh
# Purpose : copy this project (the working copy) into the logistic/ folder of
#           the group's GitHub repo, so the repo always mirrors what we render.
# Input   : this project folder
# Output  : ../regression-analysis-assignment-repo/logistic/
# Why     : we keep working here (paths and .Rproj unchanged); the repo is a
#           publish copy. The assignment brief (.docx) is course material and
#           is never copied. --delete keeps the copy exact (files removed here
#           are removed there too), but only inside logistic/.
# Usage   : run from the project root:  bash tools/sync_to_repo.sh
# ---------------------------------------------------------------------------
set -euo pipefail

src="$(cd "$(dirname "$0")/.." && pwd)"
repo="$(cd "$src/.." && pwd)/regression-analysis-assignment-repo"
dest="$repo/logistic"

if [ ! -d "$repo/.git" ]; then
  echo "Repo not found at: $repo" >&2
  exit 1
fi

mkdir -p "$dest"
rsync -a --delete \
  --exclude '*.docx' \
  --exclude '~$*' \
  --exclude '.DS_Store' \
  --exclude '.Rproj.user/' \
  --exclude '.Rhistory' \
  --exclude '.RData' \
  --exclude '.Ruserdata' \
  --exclude '.quarto/' \
  --exclude 'report/*_files/' \
  "$src/" "$dest/"

echo "Synced to $dest"
git -C "$repo" status --short | head -40
