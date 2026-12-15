#!/usr/bin/env bash
# The nix-cache-push action's step, shared with nix-cache-build. Settings come from the
# environment the action sets.
set -euo pipefail
flake="$DLPIPE_FLAKE"
if [ -z "$flake" ]; then
  if [ -n "$ACTION_REPO" ]; then flake="github:$ACTION_REPO/$ACTION_REF"; else flake="."; fi
fi
key="$RUNNER_TEMP/dlpipe-nix-signing-key"
trap 'rm -f "$key"' EXIT
(umask 077 && printf '%s\n' "$NIX_SIGNING_KEY" > "$key")
paths=()
read -r -a paths <<< "$PUSH_PATHS" || true
if [ -n "$PATHS_FILE" ]; then
  mapfile -t listed < <(grep -v '^[[:space:]]*$' "$PATHS_FILE" || true)
  paths+=("${listed[@]}")
fi
if [ "${#paths[@]}" -eq 0 ]; then
  echo "nothing to push"
  exit 0
fi
upstream=(--all)
if [ -n "$UPSTREAM" ]; then upstream=(--upstream "$UPSTREAM"); fi
# A store path (a pinned build in the cache) is fetched from the substituters and run as is;
# anything else is a flake reference.
case "$flake" in
  /nix/store/*) nix-store --realise "$flake" > /dev/null; tool=("$flake/bin/dlpipe-nix-cache") ;;
  *) tool=(nix --extra-experimental-features 'nix-command flakes' run "$flake#nix-cache" --) ;;
esac
"${tool[@]}" \
  push --secret-key-file "$key" "${upstream[@]}" "${paths[@]}"
