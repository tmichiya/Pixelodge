# usage: clean.sh; removes the worktrees of the lanes from the repository
. "$(dirname "$0")/env.sh"
for d in "$WORK"/L*/wt; do [ -d "$d" ] && git -C "$REPO" worktree remove "$d"; done; git -C "$REPO" worktree list
