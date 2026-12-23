S=/e/Claude/hunter-godot/testkit
run() { n=$1; shift; T=${T:-400} bash $S/at.sh $n "$@" > $S/at/$n.txt 2>&1; echo "$n: $(grep -E 'FAILS=|TIMEOUT|exit' $S/at/$n.txt | tr '\n' ' ') $(grep -h 'CHECK FAIL\|SCRIPT ERROR\|Parse Error' $S/at/$n/l.log | sort | uniq -c | cut -c1-230 | head -6)"; }
for a in "$@"; do n=${a%% world_dir*}; run ${n//[ =]/_} $a; done
