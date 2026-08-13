#!/usr/bin/env bash
# shellcheck shell=bash
# Parsing and rendering helpers for ssh-config-build. Sourced, not executed.

trim() {
  printf '%s' "$1" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'
}

unquote() {
  local value=$1
  case $value in
    '"'*)
      value=${value#'"'}
      value=${value%'"'}
      ;;
    "'"*)
      value=${value#"'"}
      value=${value%"'"}
      ;;
  esac
  printf '%s' "$value"
}

normalize_key() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr ' ' '_'
}

ssh_key() {
  case $1 in
    hostname) printf 'HostName' ;;
    user) printf 'User' ;;
    port) printf 'Port' ;;
    identity) printf 'IdentityFile' ;;
    proxy) printf 'ProxyJump' ;;
    forward_agent) printf 'ForwardAgent' ;;
    server_alive_interval) printf 'ServerAliveInterval' ;;
    server_alive_count_max) printf 'ServerAliveCountMax' ;;
    *) return 1 ;;
  esac
}

parse_config() {
  local file=$1
  local line key value section='' order='' name=''
  local -a pending=()

  flush_fragment() {
    if [ -z "$name" ]; then
      return 0
    fi
    printf 'FRAGMENT\t%s\t%s\n' "${order:-999}" "$name"
    local item
    for item in "${pending[@]}"; do
      printf 'FIELD\t%s\t%s\n' "$name" "$item"
    done
    pending=()
    name=''
  }

  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%%#*}
    line=$(trim "$line")
    if [ -z "$line" ]; then
      continue
    fi
    case $line in
      defaults:)
        section=defaults
        continue
        ;;
      fragments:)
        section=fragments
        continue
        ;;
      -*)
        flush_fragment
        section=fragment
        order=''
        line=$(trim "${line#-}")
        ;;
    esac
    key=$(normalize_key "$(trim "${line%%:*}")")
    value=$(unquote "$(trim "${line#*:}")")
    if [ "$section" = defaults ]; then
      printf 'DEFAULT\t%s\t%s\n' "$key" "$value"
    elif [ "$section" = fragment ]; then
      case $key in
        order) order=$value ;;
        name) name=$value ;;
        *) pending+=("$key=$value") ;;
      esac
    fi
  done < "$file"
  flush_fragment
}

build_config() {
  local file=$1
  local tag a b c entry key value name order
  local -A defaults=() orders=() fields=()
  local -a names=()

  while IFS=$'\t' read -r tag a b c; do
    case $tag in
      DEFAULT) defaults["$a"]=$b ;;
      FRAGMENT)
        orders["$b"]=$a
        names+=("$b")
        ;;
      FIELD) fields["$b.$a"]=$c ;;
    esac
  done < <(parse_config "$file")

  for entry in "${!fields[@]}"; do
    key=${entry#*.}
    if [ "$key" != host ] && ! ssh_key "$key" >/dev/null 2>&1; then
      printf 'unknown field: %s\n' "$key" >&2
      return 1
    fi
  done

  for key in server_alive_interval server_alive_count_max; do
    value=${defaults[$key]:-}
    if [ -n "$value" ]; then
      printf 'Host *\n    %s %s\n\n' "$(ssh_key "$key")" "$value"
    fi
  done

  while IFS=$'\t' read -r order name; do
    if [ -z "$name" ]; then
      continue
    fi
    printf 'Host %s\n' "${fields["$name.host"]:-}"
    for key in hostname user port identity proxy forward_agent; do
      value=${fields["$name.$key"]:-}
      if [ -n "$value" ]; then
        printf '    %s %s\n' "$(ssh_key "$key")" "$value"
      fi
    done
    printf '\n'
  done < <(for name in "${names[@]}"; do printf '%s\t%s\n' "${orders[$name]}" "$name"; done | sort -s -t$'\t' -k1,1n)
}
