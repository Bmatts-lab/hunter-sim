# the whole suite for 0.20: everything from before, the new modes, OpenGL, a small window and two players
K=/e/Claude/hunter-godot/testkit; W() { cygpath -m $(mktemp -d $K/at/world.XXXX); }
bash $K/mp.sh | grep -E "exit|FAIL"
bash $K/suite.sh "rut reserve=cascade" "rut reserve=granite" "winter reserve=granite" "winter reserve=prairie" "trailcam reserve=cascade" "trailcam reserve=granite" "weather reserve=cascade" "hides reserve=granite"
for r in northwoods granite cascade prairie; do bash $K/suite.sh "keep reserve=$r world_dir=$(W)"; done
G="--rendering-method gl_compatibility"
for t in "rut reserve=granite" "trailcam reserve=northwoods" "winter reserve=northwoods" "shots reserve=granite"; do PRE="$G" T=500 bash $K/at.sh gl_${t%% *} $t | grep -E "exit|FAIL"; done
PRE="--resolution 1280x720" T=300 bash $K/at.sh small trailcam reserve=northwoods | grep -E "exit|FAIL"
bash $K/s3.sh
