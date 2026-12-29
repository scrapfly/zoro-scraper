#!/usr/bin/env bash
# Stage the two maintained files from a full checkout of the collection.
set -euo pipefail
upstream=${1:?Pass the path to the source repository}
prefix=zoro-scraper
source_sha=$(git -C "$upstream" rev-parse --verify 'HEAD^{commit}')
previous=$(awk '$1=="source" {print $2}' UPSTREAM)
[[ $previous =~ ^[0-9a-f]{40}$ ]]
git -C "$upstream" merge-base --is-ancestor "$previous" "$source_sha"
git diff --quiet HEAD --
# Review the required job list if the upstream test contract changed.
git -C "$upstream" diff --quiet "$previous" "$source_sha" -- "$prefix/test.py"
git -C "$upstream" diff --quiet "$previous" "$source_sha" -- LICENSE
test "$(git hash-object LICENSE)" = "$(git -C "$upstream" rev-parse "$source_sha:LICENSE")"
tree=$(git -C "$upstream" rev-parse "$source_sha:$prefix")
split=$(git -C "$upstream" subtree split --quiet --prefix="$prefix" "$source_sha")
test "$(git -C "$upstream" rev-parse "$split^{tree}")" = "$tree"

project() {
  local revision=$1 file=$2
  if [[ ${file##*/} == pyproject.toml ]]; then
    git -C "$upstream" show "$revision:$file" | sed -E 's/^license = "(NPOS-3[.]0|NPOS_3[.]0)"$/license = "NPOSL-3.0"/'
  else
    git -C "$upstream" show "$revision:$file"
  fi
}

for file in zoro.py pyproject.toml; do
  test "$(git -C "$upstream" ls-tree "$split" -- "$file" | cut -d' ' -f1)" = 100644
  test -f "$file" && test ! -L "$file" || exit 1
  test "$(git hash-object "$file")" = "$(project "$previous" "$prefix/$file" | git hash-object --stdin)"
done

if git -C "$upstream" diff --quiet "$previous" "$source_sha" -- "$prefix/zoro.py" "$prefix/pyproject.toml"; then
  echo "No module or dependency change at $source_sha ($tree)."
  exit 0
fi
for file in zoro.py pyproject.toml; do
  project "$split" "$file" > "$file"
done
printf 'source %s\nprefix %s\nsplit %s\ntree %s\n' "$source_sha" "$prefix" "$split" "$tree" > UPSTREAM
git add -- zoro.py pyproject.toml UPSTREAM
git diff --cached --check
git diff --cached --stat
