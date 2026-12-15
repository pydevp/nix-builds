#!/usr/bin/env bash
# Every top-level folder with a flake.nix is a target. For each, lists the packages (for $SYSTEM)
# that none of the caches have yet, and writes the build matrix to $GITHUB_OUTPUT's `targets`:
# [{"name": "<folder>", "installables": "./<folder>#<pkg> ..."}]. FORCE=true lists everything.
# Caches: $CACHE_URL (if set), then cache.nixos.org.
set -euo pipefail
system=${SYSTEM:-x86_64-linux}
nix=(nix --extra-experimental-features 'nix-command flakes')
caches=()
[ -n "${CACHE_URL:-}" ] && caches+=("${CACHE_URL%/}")
caches+=(https://cache.nixos.org)

cached() {
  local c
  for c in "${caches[@]}"; do
    curl -sf -o /dev/null "$c/$1.narinfo" && return 0
  done
  return 1
}

summary=${GITHUB_STEP_SUMMARY:-/dev/null}
log=${TMPDIR:-/tmp}/plan-eval.log
printf '| target | store path | status |\n|---|---|---|\n' >> "$summary"
targets='[]'
broken=0
for f in */flake.nix; do
  dir=${f%/flake.nix}
  # One folder that no longer evaluates (say, after a refresh) is reported; the rest go on.
  if ! outs=$("${nix[@]}" eval --json "./$dir#packages.$system" \
    --apply 'builtins.mapAttrs (_: p: p.outPath)' 2> "$log"); then
    echo "::error title=$dir does not evaluate::$(grep 'error: .' "$log" | tail -1 | sed 's/^ *//')"
    printf '| %s | | **does not evaluate** |\n' "$dir" >> "$summary"
    broken=$((broken + 1))
    continue
  fi
  todo=()
  while IFS=$'\t' read -r pkg out; do
    hash=$(basename "$out" | cut -d- -f1)
    if [ "${FORCE:-false}" != true ] && cached "$hash"; then
      status=cached
    else
      status=build
      todo+=("./$dir#$pkg")
    fi
    echo "$dir#$pkg: $status ($out)"
    printf '| %s | `%s` | %s |\n' "$dir#$pkg" "$out" "$status" >> "$summary"
  done < <(jq -r 'to_entries[] | "\(.key)\t\(.value)"' <<< "$outs")
  if [ ${#todo[@]} -gt 0 ]; then
    targets=$(jq -c --arg n "$dir" --arg i "${todo[*]}" '. + [{name: $n, installables: $i}]' <<< "$targets")
  fi
done

echo "targets: $targets"
echo "targets=$targets" >> "${GITHUB_OUTPUT:-/dev/null}"
# The others still build; the plan job shows red so a broken target gets noticed.
[ "$broken" -eq 0 ] || { echo "$broken target(s) do not evaluate"; exit 1; }
