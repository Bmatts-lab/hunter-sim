S=/e/Claude/hunter-godot/testkit
cd /e/Claude/hunter-godot; V=${V:?give the version, e.g. V=0.19.0 bash build_release.sh}
[ -d build/HunterSim/Saved ] && { echo "a Saved folder is in the build, stopping"; exit 1; }
rm -rf build/HunterSim; mkdir -p build/HunterSim
tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path project --export-release "Windows" "../build/HunterSim/HunterSim.exe" > build/export.log 2>&1; echo "windows export: $?"
grep -iE "^ERROR|SCRIPT ERROR" build/export.log | sort | uniq -c | head -5
cp project/CREDITS.md CHANGELOG.md THIRD_PARTY_LICENSES.txt "README - How to play.txt" share_extras/*.bat build/HunterSim/
ls -la build/HunterSim | awk '{print $5, $9, $10, $11}' | head -20
export EXE=/e/Claude/hunter-godot/build/HunterSim/HunterSim.exe
rm -f $S/worlds/*
for t in "pad reserve=cascade" "onehand reserve=cascade" "lessons reserve=cascade" "peace reserve=cascade" "hunt reserve=cascade" "savefile reserve=cascade"; do bash $S/suite.sh "$t" 2>&1 | cut -c1-260 | sed "s/^/EXE /"; done
PRE="--rendering-method gl_compatibility" T=300 bash $S/at.sh exe_gl hunt reserve=granite | grep -E "exit|FAIL"
bash $S/mp.sh | grep -E "exit|FAIL"
# an ordinary start with a new hunter, and one with a COPY of the real hunter's save, both away from the build folder
rm -rf $S/n19 $S/n19real; mkdir -p $S/n19 $S/n19real; cp "/e/Hunter Sim/HunterSim/Saved/"*.json $S/n19real/
for d in n19 n19real; do timeout 30 "$EXE" -- save_dir=$(cygpath -m $S/$d) > $S/$d.log 2>&1; echo "normal start $d: $(grep -E 'SCRIPT ERROR|^ERROR' $S/$d.log | grep -vcE 'Unreferenced static|leaked at exit|in use exist at exit') errors; saved: $(ls $S/$d | tr '\n' ' ')"; done
unset EXE
ls build/HunterSim | grep -i saved && echo "WARNING: Saved folder in the build"
rm -f HunterSim-v$V-windows.zip
powershell -NoProfile -Command "Compress-Archive -Path 'build\\HunterSim' -DestinationPath 'HunterSim-v$V-windows.zip'"; echo "zip: $?"
python project/tools/build_mac.py 2>&1 | tail -12
ls -la HunterSim-v$V-*; sha256sum HunterSim-v$V-*
git status --short | head; echo BUILDDONE
