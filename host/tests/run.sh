#!/bin/bash
unset JAVA_TOOL_OPTIONS _JAVA_OPTIONS
export EGL_PLATFORM=surfaceless
# run.sh NAME [props] : builds tests/src/NAME.java into a MIDlet and plays tests/NAME.txt
cd "$(dirname "$0")"; N=$1; O=out/$N; R=../../java/build; mkdir -p $O/cls/res $O/data
javac -nowarn -Xlint:-options -source 8 -target 8 -encoding UTF-8 -bootclasspath $R/minijvm_rt.jar:$R/j2me_api.jar -d $O/cls src/$N.java 2>&1 | grep -A2 error
echo hello > $O/cls/res/data.txt; [ -d res/$N ] && cp -r res/$N/. $O/cls/
printf 'Manifest-Version: 1.0\nMIDlet-Name: %s\nMIDlet-Version: 1.0\nMIDlet-Vendor: test\nMIDlet-1: %s, , %s\nMicroEdition-Profile: MIDP-2.0\nMicroEdition-Configuration: CLDC-1.1\n' $N $N $N > $O/m.mf
jar cfm $O/$N.jar $O/m.mf -C $O/cls .
[ -n "$BUILD_ONLY" ] && exit 0
timeout ${T:-60} ../build/jlhost $R $O/data $O/$N.jar ${S:-$N.txt} $O ${2:-props.txt}
echo "exit $?"
