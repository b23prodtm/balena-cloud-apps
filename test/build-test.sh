#!/usr/bin/env bash
set -eu

echo "Début du script build-test.sh"
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
echo "Répertoire du script : $script_dir"
vendord="$script_dir/../vendor/cni"
testd="$script_dir/build"

chkSet="x${DEBIAN_FRONTEND:-}"
[ "$chkSet" = 'x' ] && unset DEBIAN_FRONTEND || DEBIAN_FRONTEND=${chkSet:1}

# shellcheck disable=SC1090
. "$vendord/init_functions.sh"

function test_deploy() {
  # x86_64
  args=( "$testd" --no-ssh "3" --nobuild --exit )
  # shellcheck disable=SC1090
  # Call script directly with proper array expansion to avoid word-splitting pitfalls
  "$vendord/balena_deploy.sh" "${args[@]}" || true
  grep -q "intel-nuc" < "$testd/balena-storage/Dockerfile.x86_64"
}
function test_deploy_2() {
  # aarch64
  args=( "$testd" "arm64" --nobuild --exit )
  # shellcheck disable=SC1090
  "$vendord/balena_deploy.sh" "${args[@]}" || true
  grep -q "generic-aarch64" < "$testd/balena-storage/Dockerfile.aarch64"
}
function test_deploy_3() {
  # armhf
  args=( "$testd" "1" --nobuild --exit )
  # shellcheck disable=SC1090
  "$vendord/balena_deploy.sh" "${args[@]}" || true
  grep -q "raspberrypi3" < "$testd/balena-storage/Dockerfile.armhf"
}
function test_docker() {
  args=( "${testd}/balena-storage" "betothreeprod/raspberrypi3:latest" "armhf" )
  # shellcheck disable=SC1090
  "$vendord/docker_build.sh" "${args[@]}" || true
  docker image ls -q "${args[2]}*"
}
function test_git_fix() {
  args=( "https://github.com/b23prodtm/balena-cloud-apps.git" "balena-cloud-apps" "1" )
  cd "$testd" && \
  git clone "${args[0]}"
  # shellcheck disable=SC1090,SC2015
  cd "${args[1]}" && \
  bash -c "$vendord/git_fix_issue.sh ${args[2]}" || true
}
function test_git_fix_close() {
  test_git_fix
  args=( "1" "master" )
  # shellcheck disable=SC1090
  bash -c "$vendord/git_fix_issue_close.sh ${args[*]}" || true
  cd "$testd" && rm -Rf balena-cloud-apps
}
function test_update() {
  args=( "$testd" )
  # shellcheck disable=SC1090
  bash -c "$vendord/update_templates.sh ${args[*]}" || true
}

test_deploy
results=( "$?" )
test_deploy_2
results+=( "$?" )
test_deploy_3
results+=( "$?" )
#test_docker
#results+=( "$?" )
#test_git_fix
#results+=( "$?" )
#test_git_fix_close
#results+=( "$?" )
#test_update
#results+=( "$?" )

for r in "${!results[@]}"; do
    (( n=r+1 ))
    rt="${results[$r]}"
    if [ "$(( rt&1 ))" -gt 0 ]; then
      log_failure_msg "test n°$n FAIL"
      exit "${results[$r]}"
    else
      log_success_msg "test n°$n PASS"
    fi
done

# balena_check: a compose the deploy button cannot read as-is must fail,
# a clean one must pass.
function test_balena_check() {
  local tmp
  tmp="$(mktemp -d)"
  cat > "$tmp/docker-compose.yml" <<'YAML'
services:
  web:
    build:
      context: ./web
      dockerfile: Dockerfile.%%BALENA_ARCH%%
    secrets:
      - app_secret
    ports:
      - "${WEB_PORT:-8080}:80"
secrets:
  app_secret:
    file: ./secret.txt
YAML
  if bash "$vendord/balena_check.sh" "$tmp"; then
    echo "balena_check should have rejected the faulty compose"
    rm -rf "$tmp"
    return 1
  fi
  cat > "$tmp/docker-compose.yml" <<'YAML'
services:
  web:
    build:
      context: ./web
    ports:
      - "80:80"
YAML
  bash "$vendord/balena_check.sh" "$tmp"
  local rc=$?
  rm -rf "$tmp"
  return $rc
}
test_balena_check

# balena_prepare: root compose rewritten without dockerfile:/secrets:
# and validated by balena_check.
function test_balena_prepare() {
  local tmp
  tmp="$(mktemp -d)"
  mkdir -p "$tmp/web"
  cat > "$tmp/docker-compose.template" <<'YAML'
services:
  web:
    build:
      context: ./web
      dockerfile: Dockerfile.%%BALENA_ARCH%%
    secrets:
      - app_secret
    ports:
      - "80:80"
secrets:
  app_secret:
    file: ./secret.txt
YAML
  bash "$vendord/balena_prepare.sh" "$tmp" --no-commit
  local rc=$?
  if [ "$rc" -ne 0 ]; then rm -rf "$tmp"; return "$rc"; fi
  if grep -q 'dockerfile:' "$tmp/docker-compose.yml"; then rm -rf "$tmp"; return 1; fi
  if grep -q 'secrets:' "$tmp/docker-compose.yml"; then rm -rf "$tmp"; return 1; fi
  rm -rf "$tmp"
  return 0
}
test_balena_prepare

# CLI help/manuals: every bin command must display help and exit 0
# without running its normal side effects.
function test_cli_help() {
  local script name output
  for script in "$vendord"/*.sh; do
    name="$(basename "$script" .sh)"
    output="$(bash "$script" --help)"
    case "$output" in
      *"Usage"*) ;;
      *)
        echo "help output missing Usage for $name"
        return 1
        ;;
    esac
    if [ ! -f "$script_dir/../man/$name.1" ]; then
      echo "manual page missing for $name"
      return 1
    fi
    if ! grep -q "\"./man/$name.1\"" "$script_dir/../package.json"; then
      echo "package.json man entry missing for $name"
      return 1
    fi
  done
  grep -q '"license": "Apache-2.0"' "$script_dir/../package.json"
  grep -q 'Apache License' "$script_dir/../LICENSE"
  grep -q 'Apache License, Version 2.0' "$script_dir/../NOTICE"
}
test_cli_help
