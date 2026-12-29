#!/usr/bin/env bash
# Stage the two maintained files from a full checkout of the collection.
set -euo pipefail
upstream=${1:?Pass the path to the source repository}
prefix=zoro-scraper
source_sha=$(git -C "$upstream" rev-parse --verify 'HEAD^{commit}')
previous=$(awk '$1=="source" {print $2}' UPSTREAM)
[[ $previous =~ ^[0-9a-f]{40}$ ]]
# A later merge elsewhere in the collection does not invalidate this scraper's tests.
if [[ -n ${2:-} ]]; then
  [[ $2 =~ ^[0-9a-f]{40}$ ]]
  git -C "$upstream" merge-base --is-ancestor "$2" "$source_sha"
  if [[ ${GITHUB_EVENT_NAME:-} == schedule ]] && git -C "$upstream" merge-base --is-ancestor "$2" "$previous"; then
    git -C "$upstream" merge-base --is-ancestor "$previous" "$source_sha"
    echo "The scheduled run is already covered by $previous."
    exit 0
  fi
  git -C "$upstream" diff --quiet "$2" "$source_sha" -- "$prefix" LICENSE
  source_sha=$2
fi
git -C "$upstream" merge-base --is-ancestor "$previous" "$source_sha"
git diff --quiet HEAD --
# Read test names without importing code from the collection.
python3 -I - "$upstream" "$prefix" "$previous" "$source_sha" "${3:-}" <<'PY'
import ast
import subprocess
import sys
from pathlib import Path

_, collection, prefix, previous, source, results = sys.argv


def tests(revision: str) -> set[str]:
    path = f"{revision}:{prefix}/test.py"
    data = subprocess.check_output(["git", "-C", collection, "show", path])
    names = set()

    for node in ast.parse(data).body:
        if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef)):
            if node.name.startswith("test_"):
                if node.name in names:
                    sys.exit(f"Duplicate test {node.name}")

                names.add(node.name)

    if not names:
        sys.exit(f"No tests in {path}")

    return names


current = tests(source)
removed = tests(previous) - current
if removed:
    sys.exit(f"Review removed tests {sorted(removed)}")

if results:
    passed = set(Path(results).read_text().splitlines())
    missing = {f"test ({prefix}, {name})" for name in current} - passed
    if missing:
        sys.exit(f"Missing successful jobs {sorted(missing)}")
PY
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
