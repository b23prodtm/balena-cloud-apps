#!/usr/bin/env bash
# balena_check - lint a root docker-compose.yml the way the balenaCloud
# one-click deploy button will read it: as-is, without any template
# substitution (the balena-cloud-apps filter does not run on that path).
#
# Usage: balena_check [project_dir|compose_file]
# Exit codes: 0 = clean, 1 = problems found, 2 = usage/file error.

set -u

target=${1:-.}
compose=""
if [ -d "$target" ]; then
  compose="$target/docker-compose.yml"
elif [ -f "$target" ]; then
  compose="$target"
else
  printf 'balena_check: not found: %s\n' "$target" >&2
  exit 2
fi

if [ ! -f "$compose" ]; then
  printf 'balena_check: no docker-compose.yml in %s\n' "$target" >&2
  exit 2
fi

errors=0
report() {
  printf 'ERROR %s:%s: %s\n' "$compose" "$1" "$2"
  errors=$((errors + 1))
}

# 1. Leftover %%PLACEHOLDER%% template variables: balenaCloud will not
#    substitute them on the deploy-button path.
while IFS=: read -r line_no _; do
  [ -n "$line_no" ] || continue
  report "$line_no" "unsubstituted %%...%% placeholder (deploy button does not run the balena-cloud-apps filter)"
done <<EOF
$(grep -n '%%[A-Za-z0-9_]*%%' "$compose" || true)
EOF

# 2. dockerfile: fields balenaCloud cannot resolve as-is.
while IFS=: read -r line_no content; do
  [ -n "$line_no" ] || continue
  case "$content" in
    *'%%'*|*'Dockerfile.template'*)
      report "$line_no" "dockerfile: value is not resolvable as-is by balenaCloud; drop the dockerfile: field and ship Dockerfile.<arch> files"
      ;;
  esac
done <<EOF
$(grep -nE '^[[:space:]]*dockerfile:' "$compose" || true)
EOF

# 3. Docker secrets: blocks are rejected by the balena compose schema
#    ("data should NOT have additional properties").
while IFS=: read -r line_no _; do
  [ -n "$line_no" ] || continue
  report "$line_no" "secrets: block rejected by balenaCloud; use fleet/environment variables instead"
done <<EOF
$(grep -nE '^[[:space:]]*secrets:' "$compose" || true)
EOF

# 4. Port mappings with shell interpolation are rejected by balenaCloud
#    port-format validation; publish fixed numeric ports.
while IFS=: read -r line_no content; do
  [ -n "$line_no" ] || continue
  case "$content" in
    *"\${"*)
      report "$line_no" "port mapping uses \${...} interpolation; publish a fixed numeric port"
      ;;
  esac
done <<EOF
$(grep -nE '^[[:space:]]*-[[:space:]]*["'\'']?[0-9$]' "$compose" || true)
EOF

# 5. The balena public device URL tunnels to device port 80: some service
#    must publish it, otherwise the public URL returns a tunneling error.
if ! grep -qE '^[[:space:]]*-[[:space:]]*["'\'']?80:' "$compose" \
  && ! grep -qE '^[[:space:]]*published:[[:space:]]*["'\'']?80["'\'']?[[:space:]]*$' "$compose"; then
  report "0" "no service publishes port 80; the balena public URL tunnels to port 80 and will fail"
fi

if [ "$errors" -gt 0 ]; then
  printf 'balena_check: %s problem(s) in %s\n' "$errors" "$compose" >&2
  exit 1
fi

printf 'balena_check: %s OK for the balenaCloud deploy button\n' "$compose"
exit 0
