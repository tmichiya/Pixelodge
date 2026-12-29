# usage: own.sh K; runs the tests of own.txt in lane K. Each has its own launch.
# The tests of one line are a chain: the later ones start with the settings of the ones before.
. "$(dirname "$0")/env.sh"; K=$1; : > "$WORK/L$K/own.log"
while read -r line; do keep=
  for t in $line; do f=; [ -d "$TEST_FILES/settings_$t" ] && f="$TEST_FILES/settings_$t"
    ALONE=1 KEEP=$keep FIX=$f TOTAL=90 bash "$R/run.sh" $K $t </dev/null; cat "$WORK/L$K/run.log" >> "$WORK/L$K/own.log"; keep=1; done
done < <(tr -d '\r' < "$R/own.txt")
