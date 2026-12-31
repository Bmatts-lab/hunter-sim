# everything for 0.21, two at a time (each game takes about 4 GB of memory); the two-player test runs by itself at the end
K=/e/Claude/hunter-godot/testkit
T=${T:-420} bash $K/par.sh ${J:-2} \
 "partner reserve=cascade" "partner reserve=granite" "birds reserve=cascade" "birds reserve=northwoods" "passing reserve=granite" "passing reserve=prairie" "passing reserve=northwoods" "goals reserve=cascade" \
 "gl:birds reserve=cascade" "gl:goals reserve=northwoods" "small:goals reserve=cascade" "biggame reserve=granite" "biggame reserve=northwoods" "gl:biggame reserve=granite" \
 "rut reserve=cascade" "rut reserve=northwoods" "winter reserve=granite" "winter reserve=prairie" "trailcam reserve=cascade" "trailcam reserve=northwoods" "weather reserve=cascade" "hides reserve=granite" "hides reserve=cascade" \
 "world:keep reserve=northwoods" "world:keep reserve=granite" "world:keep reserve=cascade" "world:keep reserve=prairie" "world:flow reserve=granite" \
 "gl:rut reserve=granite" "gl:trailcam reserve=northwoods" "gl:winter reserve=northwoods" "gl:shots reserve=granite" "small:trailcam reserve=northwoods" \
 "vitals reserve=cascade" "vitals reserve=granite" "vitals reserve=northwoods" "herd reserve=northwoods" "herd reserve=granite" "hunt reserve=cascade" "hunt reserve=granite" "hunt reserve=northwoods" "bucks reserve=cascade" "bucks reserve=northwoods" \
 "peace reserve=granite" "savefile reserve=cascade" "savefile reserve=northwoods" "gear reserve=cascade" "gear reserve=granite" "guide reserve=cascade" "small:guide reserve=cascade" "predators reserve=prairie" "lessons reserve=cascade" "pad reserve=cascade" "onehand reserve=cascade" "trophy reserve=northwoods" "shots reserve=cascade" "lake reserve=cascade" "scenery reserve=cascade" "gl:bucks reserve=granite"
bash $K/mp.sh | grep -E "exit|FAIL"
echo SUITEDONE
