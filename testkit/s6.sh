# what the moose, pronghorn and bighorn touch
K=/e/Claude/hunter-godot/testkit
T=560 bash $K/suite.sh "vitals reserve=northwoods" "vitals reserve=granite" "goals reserve=granite" "goals reserve=northwoods" "keep reserve=northwoods" "keep reserve=granite" "keep reserve=cascade" "herd reserve=northwoods" "herd reserve=granite" "hunt reserve=granite" "hunt reserve=northwoods" "rut reserve=northwoods" "winter reserve=granite" "trailcam reserve=granite" "trailcam reserve=northwoods" "partner reserve=granite" "passing reserve=northwoods" "bucks reserve=northwoods" "peace reserve=granite" "flow reserve=granite" "savefile reserve=northwoods" "gear reserve=granite" "hides reserve=granite"
PRE="--rendering-method gl_compatibility" T=500 bash $K/at.sh gl6 biggame reserve=granite | grep -E "exit|FAIL"
bash $K/mp.sh | grep -E "exit|FAIL"
echo SUITEDONE
