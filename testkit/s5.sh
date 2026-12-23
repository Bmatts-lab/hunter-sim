# the whole suite for 0.21: the new modes, then everything from before
K=/e/Claude/hunter-godot/testkit
for r in cascade granite northwoods; do T=580 bash $K/suite.sh "partner reserve=$r" "goals reserve=$r" "birds reserve=$r"; done
bash $K/suite.sh "passing reserve=granite" "passing reserve=prairie" "goals reserve=prairie"
G="--rendering-method gl_compatibility"
for t in "birds reserve=cascade" "goals reserve=northwoods"; do PRE="$G" T=500 bash $K/at.sh gl5_${t%% *} $t | grep -E "exit|FAIL"; done
PRE="--resolution 1280x720" T=300 bash $K/at.sh small5 goals reserve=cascade | grep -E "exit|FAIL"
bash $K/s4.sh
echo SUITEDONE
