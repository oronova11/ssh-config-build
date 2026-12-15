#!/usr/bin/env bash
# shellcheck shell=bash
set -u

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/hosts.yml" <<'YAML'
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

out=$("$ROOT/bin/ssh-config-build" --config "$TMP/hosts.yml")
early=$(printf '%s\n' "$out" | grep -n 'Host early-host' | cut -d: -f1)
late=$(printf '%s\n' "$out" | grep -n 'Host late-host' | cut -d: -f1)

if [ -z "$early" ] || [ -z "$late" ]; then
  printf 'missing rendered hosts\n' >&2
  exit 1
fi

if [ "$early" -ge "$late" ]; then
  printf 'fragment order not applied\n' >&2
  exit 1
fi

printf 'order ok\n'
