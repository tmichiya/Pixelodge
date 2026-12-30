# usage: run.sh K tests...; runs the tests in lane K in one launch of the app; the log is WORK/LK/run.log
# FIX=folder: files that the settings folder has before the launch. KEEP=1: keeps the settings of the last launch.
. "$(dirname "$0")/env.sh"; K=$1; shift; L="$WORK/L$K"; cd "$L/wt" || exit 1
export APPDATA="$(cygpath -w "$L/appdata")"; A="$L/appdata/pixelorama"; mkdir -p "$A"
[ -n "$KEEP" ] || find "$A" -mindepth 1 -maxdepth 1 ! -name shader_cache -exec rm -rf {} +
[ -n "$FIX" ] && cp -r "$FIX/." "$A/"
# The tests expect the scale 100%, which is not the default one.
[ -f "$A/config.ini" ] || printf '[preferences]\n\ndisplay_scale_percent=100.0\n' > "$A/config.ini"
mkdir -p zz; for t in "$@"; do cat "$R/head.gd" "$TESTS/cases/$t.gd" > zz/$t.gd; done; cp "$R/runner.gd" zz_run.gd
printf '[autoload]\nZzRun="*res://zz_run.gd"\n[gui]\ntimers/tooltip_delay_sec=0.12\n' > override.cfg
if [ "$(cat "$L/imported" 2>/dev/null)" != "$(git rev-parse HEAD)" ]; then
  timeout 200 "$GODOT" --headless --path . --import > "$L/imp.log" 2>&1 </dev/null; git rev-parse HEAD > "$L/imported"
fi
# On a desktop of its own, so that the windows never take the focus away from other programs.
ZZ_TESTS="$*" ZZ_ALONE=$ALONE timeout ${TOTAL:-900} "$PYTHON" "$R/hidden.py" "$GODOT" --path . --language ja --windowed --resolution 1400x900 --position $((5000+K*1500)),100 > "$L/run.log" 2>&1 </dev/null
rm -rf override.cfg zz_run.gd zz_run.gd.uid zz
