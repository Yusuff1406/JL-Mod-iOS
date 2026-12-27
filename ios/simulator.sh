#!/bin/bash
# Runs the test MIDlets in the simulator and takes pictures. Needs java/build and the generated project.
cd "$(dirname "$0")"; mkdir -p ../shots; B=io.github.yusuff1406.jlmod
xcodebuild -project JLMod.xcodeproj -scheme JLMod -configuration Release -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' ARCHS=arm64 \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO > ../simulator.log 2>&1 || { grep -E "error:|Undefined" ../simulator.log | sort -u | head -30; exit 1; }
xcrun simctl list devices available | grep iPhone | head -12
U=$(xcrun simctl list devices available | grep -E "iPhone 1[5-9]" | head -1 | grep -oE "[0-9A-F-]{36}")
xcrun simctl boot "$U"; xcrun simctl bootstatus "$U" -b > /dev/null
xcrun simctl install "$U" build/Build/Products/Release-iphonesimulator/JL-Mod.app
D=$(xcrun simctl get_app_container "$U" $B data)/Documents; mkdir -p "$D"
shot() { sleep "$1"; xcrun simctl io "$U" screenshot "../shots/$2.png" > /dev/null 2>&1; echo "shot $2"; }
run() { xcrun simctl launch --terminate-running-process "$U" $B -AppleLanguages "(ru)" "$@"; }
run; shot 8 01-empty
for t in GfxTest M3GTest McTest MiscTest; do BUILD_ONLY=1 ../host/tests/run.sh $t; cp ../host/tests/out/$t/$t.jar "$D/"; done
run; shot 6 02-library
run -demo config; shot 5 03-config
run -demo settings; shot 5 04-settings
run -autorun GfxTest; shot 9 05-gfx
run -autorun GfxTest -demo menu; shot 9 06-menu
run -autorun GfxTest -demo form; shot 10 07-form
run -autorun GfxTest -demo exit; shot 12 11-after-exit; cp "$D/log.txt" ../exit.log
run -autorun McTest -demo edit; shot 9 12-edit
run -autorun GfxTest -demo digits; shot 9 13-digits
BUILD_ONLY=1 ../host/tests/run.sh LangTest; cp ../host/tests/out/LangTest/LangTest.jar "$D/"; run; sleep 5
for l in "" kk-KZ; do run -autorun LangTest -gameLanguage "$l"; sleep 7; grep "##" "$D/log.txt"; done
run -autorun M3GTest; shot 9 08-m3g; cp "$D/log.txt" ../m3g.log
run -autorun McTest; shot 9 09-mascot; cp "$D/log.txt" ../mascot.log
run -autorun MiscTest; shot 25 10-misc; cp "$D/log.txt" ../misc.log
# Adding a game with the "+" button and from the Files application
xcrun simctl terminate "$U" $B; rm -rf "$D"/apps/GfxTest "$D"/data/GfxTest "$D"/configs/GfxTest; mkdir -p "$D/files" /tmp/jlshots
cp ../host/tests/out/GfxTest/GfxTest.jar "$D/files/"
xcodebuild test -project JLMod.xcodeproj -scheme Check -only-testing:Check/ImportTests/test1Picker -destination "id=$U" -derivedDataPath build ARCHS=arm64 CODE_SIGN_IDENTITY=- > ../check-run.log 2>&1
grep -E "error:|Test Case|\\[check\\]" ../check-run.log | tail -40; cp /tmp/jlshots/*.png ../shots/
grep "##" ../misc.log | head -60
ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i jl-mod && cp ~/Library/Logs/DiagnosticReports/JL-Mod* .. ; for f in ../JL-Mod*.ips; do [ -f "$f" ] && mv "$f" "$f.log"; done; true
