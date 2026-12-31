# bash par.sh <how many at once> <test> <test> ... : independent tests side by side, a line for each.
# "gl:" in front runs it in OpenGL, "small:" in a 1280x720 window, "world:" gives it a fresh folder for the saved animals.
S=/e/Claude/hunter-godot/testkit; J=$1; shift; D=$(mktemp -d $S/at/par.XXXX)
one() {
  t="$1"; pre=""; tag=""; w=""
  while :; do case "$t" in
    gl:*) pre="--rendering-method gl_compatibility"; tag=gl_; t=${t#gl:};;
    small:*) pre="--resolution 1280x720"; tag=small_; t=${t#small:};;
    world:*) w="world_dir=$(cygpath -m $(mktemp -d $S/at/world.XXXX))"; t=${t#world:};;
    *) break;; esac; done
  k=${t%% spots=*}; k=${k%% profile=*}; n=$tag${k//[ =:\/]/_}; n=${n:0:60}; t0=$SECONDS
  PRE="$pre" T=${T:-300} bash $S/at.sh $n $t $w > $S/at/$n.txt 2>&1
  echo "$n: $(grep -E 'FAILS=|exit' $S/at/$n.txt | tr '\n' ' ') $((SECONDS - t0))s $(grep -h 'CHECK FAIL\|SCRIPT ERROR\|Parse Error' $S/at/$n/l.log | sort | uniq -c | cut -c1-230 | head -6)"
}
export -f one; export S EXE T
printf '%s\n' "$@" | xargs -d '\n' -P $J -I{} bash -c 'one "$1"' _ {}
echo PARDONE
