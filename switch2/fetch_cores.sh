#!/bin/bash
# Fetch every core source listed in switch2/cores.lock into $SW2_WORK:
# a shallow clone of the pinned commit (with submodules where marked), then the
# core's patch from switch2/patches. A checkout that already exists is left
# alone if it is at the pinned commit; otherwise the script stops, so local
# work is never overwritten. Needs only git and network access.
#   fetch_cores.sh [name ...]   limit to checkouts whose path ends in a name
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)/env.sh" || exit 1
LOCK=$SW2_REPO/switch2/cores.lock
PATCHES=$SW2_REPO/switch2/patches
fail=0
while read -r path url commit patch sub; do
  case "$path" in ''|\#*) continue;; esac
  if [ $# -gt 0 ]; then
    hit=0; for n in "$@"; do [ "$(basename "$path")" = "$n" ] && hit=1; done
    [ $hit -eq 1 ] || continue
  fi
  dir=$SW2_WORK/$path
  if [ -d "$dir/.git" ]; then
    have=$(git -C "$dir" rev-parse HEAD)
    if [ "$have" != "$commit" ]; then
      echo "STOP $path is at $have, lock says $commit; move it aside first" >&2; fail=1; continue
    fi
    echo "have $path"; continue
  fi
  echo "fetch $path @ ${commit:0:10}"
  mkdir -p "$dir"
  if ! ( cd "$dir" && git init -q && git remote add origin "$url" \
        && git fetch -q --depth 1 origin "$commit" && git checkout -q FETCH_HEAD \
        && { [ "$sub" != sub ] || git submodule update -q --init --recursive --depth 1; } ); then
    echo "FAIL fetch $path" >&2; fail=1; continue
  fi
  if [ "$patch" != "-" ]; then
    if git -C "$dir" apply --whitespace=nowarn "$PATCHES/$patch"; then echo "  patched $patch"
    else echo "FAIL patch $patch on $path" >&2; fail=1; fi
  fi
done < "$LOCK"
exit $fail
