# usage: quick.sh [COMMIT [tests...]]; the tests of basic.txt, those that mention a file that is changed since origin/master, and the given ones
. "$(dirname "$0")/env.sh"; C=$(git -C "$REPO" rev-parse "${1:-HEAD}") || exit 1; shift; cd "$TESTS/cases"
N=$(git -C "$REPO" diff --name-only origin/master...$C -- src addons | grep -E '\.(gd|tscn|gdshader)$' | xargs -rn1 basename | sed 's/\..*//' | sort -u | grep -vxE 'Global|Tools|Main|TopMenuContainer|UI')
M=$(for f in $N; do grep -lw "$f" *.gd; done | sed 's/\.gd//')
T=$(printf '%s\n' $(tr -d '\r' < "$R/basic.txt") $M "$@" | sort -uV | grep -vxFf <(tr -d '\r' < "$R/own.txt" | tr ' ' '\n')); echo $T
bash "$R/all.sh" $C $T
