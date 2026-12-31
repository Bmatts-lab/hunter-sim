S=/e/Claude/hunter-godot/testkit
cd /e/Claude/hunter-godot; V=${V:?give the version, e.g. V=0.19.0 bash build_release.sh}
[ -d build/HunterSim/Saved ] && { echo "a Saved folder is in the build, stopping"; exit 1; }
rm -rf build/HunterSim; mkdir -p build/HunterSim
tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path project --export-release "Windows" "../build/HunterSim/HunterSim.exe" > build/export.log 2>&1; echo "windows export: $?"
grep -iE "^ERROR|SCRIPT ERROR" build/export.log | sort | uniq -c | head -5
cp project/CREDITS.md CHANGELOG.md THIRD_PARTY_LICENSES.txt "README - How to play.txt" share_extras/*.bat build/HunterSim/
ls -la build/HunterSim | awk '{print $5, $9, $10, $11}' | head -20
export EXE=/e/Claude/hunter-godot/build/HunterSim/HunterSim.exe

# the finished exe, two at a time (each game takes about 4 GB of memory); the two-player test by itself
T=${T:-420} bash $S/par.sh ${J:-2} "partner reserve=granite" "passing reserve=cascade" "hall reserve=granite" "gl:hall reserve=northwoods" "cliff reserve=granite n=5" "photos reserve=prairie spots=E:/Claude/hunter-godot/testkit/data/spots.json" \
 "goals reserve=northwoods" "goals reserve=prairie" "birds reserve=cascade" "biggame reserve=granite" "biggame reserve=northwoods" "vitals reserve=granite" "rut reserve=northwoods" "winter reserve=granite" "trailcam reserve=cascade" "vitals reserve=cascade" "trophy reserve=northwoods" "guide reserve=cascade" \
 "bucks reserve=northwoods" "pad reserve=cascade" "lessons reserve=cascade" "peace reserve=granite" "hunt reserve=cascade" "savefile reserve=cascade" "world:keep reserve=northwoods" "gl:hunt reserve=granite" 2>&1 | cut -c1-260 | sed "s/^/EXE /"
bash $S/mp.sh | grep -E "exit|FAIL"
# an ordinary start with a new hunter, and one with a COPY of the real hunter's save, both away from the build folder
N=$(mktemp -d /e/Claude/hunter-godot/testkit/at/start.XXXX); mkdir -p $N/new $N/real; cp "/e/Hunter Sim/HunterSim/Saved/"*.json $N/real/
for d in new real; do timeout 30 "$EXE" -- save_dir=$(cygpath -m $N/$d) > $N/$d.log 2>&1; echo "normal start $d: $(grep -E 'SCRIPT ERROR|^ERROR' $N/$d.log | grep -vcE 'Unreferenced static|leaked at exit|in use exist at exit') errors; saved: $(ls $N/$d | tr '\n' ' ')"; done
unset EXE
ls build/HunterSim | grep -i saved && echo "WARNING: Saved folder in the build"
rm -f HunterSim-v$V-windows.zip
powershell -NoProfile -Command "Compress-Archive -Path 'build\\HunterSim' -DestinationPath 'HunterSim-v$V-windows.zip'"; echo "zip: $?"
python project/tools/build_mac.py 2>&1 | tail -12
ls -la HunterSim-v$V-*; sha256sum HunterSim-v$V-*
git status --short | head; echo BUILDDONE
