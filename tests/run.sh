#!/usr/bin/env bash
# shellcheck shell=bash
set -u

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BUILD="$ROOT/bin/ssh-config-build"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0

ok() {
  pass=$((pass + 1))
}

bad() {
  fail=$((fail + 1))
  printf 'not ok: %s\n' "$1" >&2
}

assert_contains() {
  local haystack=$1
  local needle=$2
  local label=$3
  case $haystack in
    *"$needle"*) ok ;;
    *) bad "$label" ;;
  esac
}

assert_status() {
  local expected=$1
  local actual=$2
  local label=$3
  if [ "$expected" = "$actual" ]; then
    ok
  else
    bad "$label (expected $expected, got $actual)"
  fi
}

out=$("$BUILD" --check)
assert_status 0 "$?" 'check on the repository config'

out=$("$BUILD" --dry-run)
assert_status 0 "$?" 'dry run exits zero'
assert_contains "$out" 'Host *' 'defaults block is rendered'
assert_contains "$out" 'ServerAliveInterval 30' 'keepalive default is mapped'
assert_contains "$out" 'Host bastion' 'bastion fragment is rendered'
assert_contains "$out" 'ProxyJump bastion' 'proxy field becomes ProxyJump'

"$BUILD" --config "$TMP/missing.yml" >/dev/null 2>&1
assert_status 2 "$?" 'missing config exits two'

"$BUILD" --bogus >/dev/null 2>&1
assert_status 2 "$?" 'unknown flag exits two'

target="$TMP/rendered.conf"
out=$("$BUILD" --output "$target")
assert_status 0 "$?" 'write mode exits zero'
assert_contains "$out" 'wrote' 'write mode reports the path'
if [ -s "$target" ]; then
  ok
else
  bad 'output file has content'
fi

cat > "$TMP/ordered.yml" <<'YAML'
fragments:
  - name: late
    order: 40
    host: late-host
    hostname: 10.0.0.40
  - name: early
    order: 5
    host: early-host
    hostname: 10.0.0.5
YAML

out=$("$BUILD" --config "$TMP/ordered.yml")
early=$(printf '%s\n' "$out" | grep -n 'Host early-host' | cut -d: -f1)
late=$(printf '%s\n' "$out" | grep -n 'Host late-host' | cut -d: -f1)
if [ -n "$early" ] && [ -n "$late" ] && [ "$early" -lt "$late" ]; then
  ok
else
  bad 'fragments sort by order'
fi

printf '%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
