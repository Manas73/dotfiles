#!/usr/bin/env bash
# Install Homebrew casks that upstream has marked `disable!`.
#
# Usage: brew_cask_bypass_disabled.sh [--check] <tap> <cask>...
#
# Homebrew has no flag to install a disabled cask, so for each cask that
# isn't installed yet this:
#   1. downloads its source from homebrew/cask at the commit the API
#      reports (so version + sha256 match what `brew info` shows),
#   2. strips the `disable!` stanza and writes it into a local tap,
#   3. installs it from that tap (--adopt, like the other casks),
#
# Then, for EVERY listed cask (newly or previously installed), it clears
# the com.apple.quarantine xattr on its .app bundles: casks are usually
# disabled for failing Gatekeeper, and brew has no --no-quarantine.
#
# Prints "changed: <cask>" for each cask it installs or un-quarantines
# (or would, with --check). Already-installed casks are never reinstalled.
set -euo pipefail

check=0
if [[ "${1:-}" == "--check" ]]; then
  check=1
  shift
fi
tap=$1
shift

brew=$(command -v brew)
installed=$("$brew" list --cask -1)

json_field() {
  # json_field <cask> <python expr on c>
  "$brew" info --cask --json=v2 "$1" |
    /usr/bin/python3 -c "import json,sys; c=json.load(sys.stdin)['casks'][0]; $2"
}

# .app bundles a cask installs, as /Applications paths.
cask_apps() {
  json_field "$1" "
for a in c.get('artifacts', []):
    for v in a.get('app', []):
        if isinstance(v, str): print('/Applications/' + v)
"
}

# unquarantine <cask>: strip com.apple.quarantine from its .app bundles.
# Prints "changed: <cask>" if any bundle still had the attribute.
unquarantine() {
  local cask=$1 app had=0
  while IFS= read -r app; do
    [[ -e "$app" ]] || continue
    if xattr -r "$app" 2>/dev/null | grep -q 'com\.apple\.quarantine'; then
      had=1
      [[ $check -eq 1 ]] || xattr -dr com.apple.quarantine "$app"
    fi
  done < <(cask_apps "$cask")
  [[ $had -eq 0 ]] || echo "changed: $cask"
}

pending=()
for cask in "$@"; do
  grep -qxF "$cask" <<<"$installed" || pending+=("$cask")
done

if [[ $check -eq 1 ]]; then
  [[ ${#pending[@]} -eq 0 ]] || printf 'changed: %s\n' "${pending[@]}"
  for cask in "$@"; do
    if grep -qxF "$cask" <<<"$installed"; then
      unquarantine "$cask"
    fi
  done
  exit 0
fi

if [[ ${#pending[@]} -gt 0 ]]; then
  # Local tap holding the patched casks; trust it so brew will load them.
  if ! "$brew" tap | grep -qxF "$tap"; then
    "$brew" tap-new --no-git "$tap" >/dev/null
  fi
  "$brew" trust --tap "$tap" >/dev/null 2>&1 || true
  casks_dir="$("$brew" --repository "$tap")/Casks"
  mkdir -p "$casks_dir"
fi

# ${a[@]+...}: bash 3.2 (macOS /bin/bash) treats an empty array as unset.
for cask in ${pending[@]+"${pending[@]}"}; do
  src_path=$(json_field "$cask" "print(c['ruby_source_path'])")
  git_head=$(json_field "$cask" "print(c.get('tap_git_head') or 'HEAD')")
  curl -fsSL "https://raw.githubusercontent.com/Homebrew/homebrew-cask/${git_head}/${src_path}" |
    sed -E '/^[[:space:]]*disable![[:space:]]/d' >"$casks_dir/$cask.rb"

  "$brew" install --cask --adopt "$tap/$cask"
  echo "changed: $cask"
done

for cask in "$@"; do
  unquarantine "$cask"
done
