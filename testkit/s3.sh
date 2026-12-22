cd /e/Claude/hunter-godot/project; K=/e/Claude/hunter-godot/testkit; 
bash $K/suite.sh "guide reserve=cascade" "bucks reserve=cascade" "hunt reserve=cascade" "hunt reserve=northwoods" "hunt reserve=granite" "gear reserve=cascade" "predators reserve=prairie" "lessons reserve=cascade" "peace reserve=granite" "pad reserve=cascade" "onehand reserve=cascade" "trophy reserve=northwoods" "shots reserve=cascade" "herd reserve=northwoods" "keep reserve=granite world_dir=$(cygpath -m $(mktemp -d /e/Claude/hunter-godot/testkit/at/world.XXXX))" "vitals reserve=cascade" "hides reserve=cascade" "savefile reserve=cascade" "lake reserve=cascade" "scenery reserve=cascade"
bash $K/suite.sh "flow reserve=granite world_dir=$(cygpath -m $(mktemp -d /e/Claude/hunter-godot/testkit/at/world.XXXX))"
PRE="--resolution 1280x720" T=300 bash $K/at.sh guide720 guide reserve=cascade | grep -E "exit|FAIL"
PRE="--rendering-method gl_compatibility" T=300 bash $K/at.sh bucksgl bucks reserve=granite | grep -E "exit|FAIL"
bash $K/mp.sh | grep -E "exit|FAIL"; echo ALLDONE
