#!/usr/bin/env bash
# Restore the exact upstream commit, not the current contents of either remote.
set -euo pipefail
dest=${1:?checkout path required}
sha=${2:?full pinned commit required}
[[ "$sha" =~ ^[0-9a-f]{40}$ ]]
export GIT_TERMINAL_PROMPT=0
[[ -d "$dest/.git" ]] || git init --quiet "$dest"
if ! git -C "$dest" cat-file -e "$sha^{commit}" 2>/dev/null; then
  git -C "$dest" -c http.lowSpeedLimit=1 -c http.lowSpeedTime=15 \
    fetch --quiet --depth=1 https://git.tartarus.org/simon/puzzles.git "$sha" ||
  git -C "$dest" -c http.lowSpeedLimit=1 -c http.lowSpeedTime=15 \
    fetch --quiet --depth=1 https://github.com/IDEMSInternational/puzzles.git "$sha"
fi
git -C "$dest" checkout --quiet --detach "$sha"
[[ "$(git -C "$dest" rev-parse HEAD)" == "$sha" ]]
git -C "$dest" diff --quiet HEAD --
