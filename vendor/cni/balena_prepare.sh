#!/usr/bin/env bash
# balena_prepare - one-shot preparation of a balena project so that the
# balenaCloud one-click deploy button can read it as-is.
#
# The deploy button reads the root docker-compose.yml without running the
# balena-cloud-apps substitution filter, so this command:
#   1. generates Dockerfile.armhf / Dockerfile.aarch64 / Dockerfile.x86_64
#      for every service (via balena_deploy, one pass per architecture),
#   2. rewrites the root docker-compose.yml from docker-compose.template
#      without the dockerfile: field and without secrets: blocks,
#   3. runs balena_check on the result and fails loudly if problems remain
#      (placeholders, interpolated ports, no service on port 80),
#   4. commits the generated files (unless --no-commit).
#
# The per-architecture CLI/CI route (docker-compose.<arch>, templates)
# is left intact.
#
# Usage: balena_prepare [project_dir] [--no-commit]
# Exit codes: 0 = prepared and clean, 1 = balena_check problems, 2 = usage.

set -eu

dir="."
commit=1
for arg in "$@"; do
  case "$arg" in
    --no-commit) commit=0 ;;
    -h|--help)
      printf 'Usage: balena_prepare [project_dir] [--no-commit]\n'
      exit 0
      ;;
    -*) printf 'balena_prepare: unknown option: %s\n' "$arg" >&2; exit 2 ;;
    *) dir="$arg" ;;
  esac
done

if [ ! -d "$dir" ]; then
  printf 'balena_prepare: not a directory: %s\n' "$dir" >&2
  exit 2
fi
dir=$(cd "$dir" && pwd)

script_dir=$(cd "$(dirname "$0")" && pwd)

# 1. Generate per-architecture Dockerfiles/compose files.
for arch in armhf aarch64 x86_64; do
  printf 'balena_prepare: generating %s files\n' "$arch"
  echo "0" | bash "$script_dir/balena_deploy.sh" "$dir" "$arch" 1 0 0 >/dev/null 2>&1 || true
done

# 2. Root compose readable as-is by the deploy button.
template="$dir/docker-compose.template"
compose="$dir/docker-compose.yml"
if [ -f "$template" ]; then
  python3 - "$template" "$compose" <<'PYEOF'
import re
import sys

src, dst = sys.argv[1], sys.argv[2]
lines = open(src).read().splitlines()
out = []
skip_indent = None
for line in lines:
    stripped = line.lstrip()
    indent = len(line) - len(stripped)
    if skip_indent is not None:
        if stripped and indent > skip_indent:
            continue
        skip_indent = None
    if re.match(r"secrets:\s*(#.*)?$", stripped):
        skip_indent = indent
        continue
    if re.match(r"dockerfile:\s*", stripped):
        continue
    out.append(line)
open(dst, "w").write("\n".join(out) + "\n")
PYEOF
  printf 'balena_prepare: wrote %s (no dockerfile: field, no secrets: blocks)\n' "$compose"
else
  printf 'balena_prepare: no docker-compose.template in %s, keeping existing docker-compose.yml\n' "$dir" >&2
fi

# 3. Verify the result the way balenaCloud will read it.
check_status=0
bash "$script_dir/balena_check.sh" "$dir" || check_status=$?

# 4. Commit generated files.
if [ "$commit" -eq 1 ]; then
  (
    cd "$dir"
    git add docker-compose.yml docker-compose.armhf docker-compose.aarch64 \
      docker-compose.x86_64 2>/dev/null || true
    find . -name 'Dockerfile.armhf' -o -name 'Dockerfile.aarch64' \
      -o -name 'Dockerfile.x86_64' | while IFS= read -r f; do
      git add "$f" 2>/dev/null || true
    done
    if git diff --cached --quiet; then
      printf 'balena_prepare: nothing new to commit\n'
    else
      git commit -m "balena_prepare: deploy-button-ready compose and Dockerfile.<arch> files"
    fi
  )
fi

exit "$check_status"
