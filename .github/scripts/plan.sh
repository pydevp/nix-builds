#!/usr/bin/env bash
# Lists the flake's packages (for $SYSTEM) whose output is in none of the caches yet, as a JSON
# array for the build matrix, in $GITHUB_OUTPUT's `targets`. FORCE=true lists every package.
# Caches: $CACHE_URL (if set), then cache.nixos.org.
set -euo pipefail
system=${SYSTEM:-x86_64-linux}
caches=()
[ -n "${CACHE_URL:-}" ] && caches+=("${CACHE_URL%/}")
caches+=(https://cache.nixos.org)

outs=$(nix --extra-experimental-features 'nix-command flakes' eval --json ".#packages.$system" \
  --apply 'builtins.mapAttrs (_: p: p.outPath)')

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
while IFS=$'\t' read -r name out; do
  hash=$(basename "$out" | cut -d- -f1)
  if [ "${FORCE:-false}" != true ] && cached "$hash"; then
    status=cached
  else
    status=build
    todo+=("$name")
  fi
  echo "$name: $status ($out)"
  printf '| %s | `%s` | %s |\n' "$name" "$out" "$status" >> "$summary"
done < <(jq -r 'to_entries[] | "\(.key)\t\(.value)"' <<< "$outs")

targets=$(printf '%s\n' "${todo[@]}" | jq -Rsc 'split("\n") | map(select(. != ""))')
echo "targets: $targets"
echo "targets=$targets" >> "${GITHUB_OUTPUT:-/dev/null}"
