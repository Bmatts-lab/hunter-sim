S=/e/Claude/hunter-godot/testkit
cd /e/Claude/hunter-godot/project; n=$1; shift; mkdir -p $S/at/$n; rm -f $S/at/$n/*.png $S/at/$n/l.log
G=/e/Claude/hunter-godot/tools/godot/Godot_v4.7.2-stable_win64_console.exe
if [ -z "$EXE" ]; then
  E=$($G --headless --path . --check-only --script res://scripts/autotest.gd 2>&1 | grep "Parse Error" | grep -vE '"Game"|"Controls"')
  if [ -n "$E" ]; then echo "$E"; exit 1; fi
fi
timeout ${T:-580} ${EXE:-$G --path .} $PRE -- autotest "$@" out=$(cygpath -m $S/at/$n) > $S/at/$n/l.log 2>&1; echo "$n exit $?"
grep -E "FAIL|ERROR|Parse|fps|at: .*gd" $S/at/$n/l.log | grep -v "_grab_camera" | head -${N:-25}
