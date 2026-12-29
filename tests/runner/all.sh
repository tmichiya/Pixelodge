# usage: all.sh [COMMIT [tests...]]; without tests: all of them. It tests a commit, not the files that are not committed.
. "$(dirname "$0")/env.sh"; C=$(git -C "$REPO" rev-parse "${1:-HEAD}") || exit 1; shift; t0=$(date +%s); T=("$@"); own=
if [ ${#T[@]} = 0 ]; then own=1; T=($(ls "$TESTS/cases" | sed 's/\.gd//' | grep -vxFf <(tr -d '\r' < "$R/own.txt" | tr ' ' '\n'))); fi
n=4; [ ${#T[@]} -lt 4 ] && n=${#T[@]}; cd "$WORK"; [ -f times.txt ] || cp "$R/times.txt" times.txt
"$PYTHON" "$R/split.py" $n ${own:+own} ${T[@]} | tr -d '\r' > lanes.txt; k=0; logs=()
while read -r line; do mkdir -p L$k
  [ -d L$k/wt ] || { rm -f L$k/imported; git -C "$REPO" worktree add -q --detach "$WORK/L$k/wt" $C; }
  git -C L$k/wt checkout -q -f --detach $C || exit 1
  { bash "$R/run.sh" $k $line </dev/null; cp L$k/run.log L$k/mix.log; [ "$own$k" = 13 ] && bash "$R/own.sh" 3; } & logs+=(L$k/mix.log); k=$((k+1))
done < lanes.txt
[ -n "$own" ] && logs+=(L3/own.log)
wait; "$PYTHON" "$R/sum.py" "$R/base.txt" ${logs[@]}; s=$?; echo "wall $(( $(date +%s)-t0 )) s"; exit $s
