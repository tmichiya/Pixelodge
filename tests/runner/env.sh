# The settings that all scripts use. They run in Git Bash on Windows.
R="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -W)"; TESTS="$(dirname "$R")"; REPO="$(dirname "$TESTS")"
: "${GODOT:?Set GODOT to the console executable of Godot, e.g. Godot_v4.8-stable_win64_console.exe}"
PYTHON="${PYTHON:-python}"; export PYTHONUTF8=1 TEST_FILES="$TESTS/files"
# Worktrees, settings and logs of the lanes, outside of the repository
WORK="${PIXELODGE_TEST_DIR:-$(cygpath -m "${TEMP:-/tmp}")/pixelodge-tests}"; mkdir -p "$WORK"
