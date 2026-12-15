#!/usr/bin/env bash
# Lists the flake's packages (for $SYSTEM) whose output is in none of the caches yet, as a JSON
# array for the build matrix, in $GITHUB_OUTPUT's `targets`. FORCE=true lists every package.
# Caches: $CACHE_URL (if set), then cache.nixos.org.
set -euo pipefail
system=${SYSTEM:-x86_64-linux}
caches=()
[ -n "${CACHE_URL:-}" ] && caches+=("${CACHE_URL%/}")
caches+=(https://cache.nixos.org)

nix=(nix --extra-experimental-features 'nix-command flakes')
# Each target is evaluated on its own, so one that no longer evaluates (say, after a refresh)
# is reported and skipped instead of holding back the rest.
mapfile -t names < <("${nix[@]}" eval --json ".#packages.$system" --apply builtins.attrNames | jq -r '.[]')

cached() {
  local hash=$1 c
  for c in "${caches[@]}"; do
    curl -sf -o /dev/null "$c/$hash.narinfo" && return 0
  done
  return 1
}

summary=${GITHUB_STEP_SUMMARY:-/dev/null}
printf '| target | store path | status |\n|---|---|---|\n' >> "$summary"
todo=()
broken=0
for name in "${names[@]}"; do
  if ! out=$("${nix[@]}" eval --raw ".#packages.$system.$name.outPath" 2> "${TMPDIR:-/tmp}/eval-$name.log"); then
    echo "::error title=$name does not evaluate::$(grep 'error: .' "${TMPDIR:-/tmp}/eval-$name.log" | tail -1 | sed 's/^ *//')"
    printf '| %s | | **does not evaluate** |\n' "$name" >> "$summary"
    broken=$((broken + 1))
    continue
  fi
  hash=$(basename "$out" | cut -d- -f1)
  if [ "${FORCE:-false}" != true ] && cached "$hash"; then
    status=cached
  else
    status=build
    todo+=("$name")
  fi
  echo "$name: $status ($out)"
  printf '| %s | `%s` | %s |\n' "$name" "$out" "$status" >> "$summary"
done

targets=$(printf '%s\n' "${todo[@]}" | jq -Rsc 'split("\n") | map(select(. != ""))')
echo "targets: $targets"
echo "targets=$targets" >> "${GITHUB_OUTPUT:-/dev/null}"
# The others still build; the plan job shows red so a broken target gets noticed.
[ "$broken" -eq 0 ] || { echo "$broken target(s) do not evaluate"; exit 1; }
