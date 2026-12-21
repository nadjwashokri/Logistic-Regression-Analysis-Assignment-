#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# sync_to_repo.sh
# Purpose : copy this project (the working copy) into the logistic/ folder of
#           the group's GitHub repo, so the repo always mirrors what we render.
# Input   : this project folder
# Output  : ../regression-analysis-assignment-repo/logistic/ and site/index.html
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

# Posit Connect Cloud publishes the report as a "Static Document" from site/.
# That folder must hold only the HTML: if it sits next to .qmd/.R files,
# Connect Cloud treats it as R content and demands a manifest.json.
mkdir -p "$repo/site"
cp "$src/report/logistic_regression.html" "$repo/site/index.html"

# Connect Cloud scans the whole repository: any .R/.qmd/.Rproj file makes it
# demand a manifest. So the static report is also kept on a separate branch,
# "publish", that holds index.html and nothing else. Built with git plumbing,
# so the working tree and the main branch are not touched.
blob=$(git -C "$repo" hash-object -w "$repo/site/index.html")
tree=$(printf '100644 blob %s\tindex.html\n' "$blob" | git -C "$repo" mktree)
parent=$(git -C "$repo" rev-parse -q --verify refs/heads/publish || true)
if [ -z "$parent" ] || [ "$(git -C "$repo" rev-parse "$parent^{tree}")" != "$tree" ]; then
  commit=$(git -C "$repo" commit-tree "$tree" ${parent:+-p "$parent"} \
           -m "Rendered report for Posit Connect Cloud (static)")
  git -C "$repo" update-ref refs/heads/publish "$commit"
  echo "Updated branch publish -> $commit"
fi

echo "Synced to $dest and $repo/site/index.html"
echo "To publish: git -C \"$repo\" push origin main publish"
git -C "$repo" status --short | head -40
