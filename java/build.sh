#!/bin/bash
# Builds j2me_api.jar: the MIDP class library that runs on top of the miniJVM runtime
set -e
D="$(cd "$(dirname "$0")" && pwd)"; O="${1:-$D/build}"
build() { # name sources resources javac-options...
  local name="$1" src="$2" res="$3"; shift 3
  rm -rf "$O/$name"; mkdir -p "$O/$name"
  find "$src" -name '*.java' > "$O/$name.txt"
  javac -nowarn -Xlint:-options -encoding UTF-8 -source 8 -target 8 "$@" -d "$O/$name" @"$O/$name.txt"
  [ -d "$res" ] && cp -r "$res/." "$O/$name/"
  jar cf "$O/$name.jar" -C "$O/$name" .
}
mkdir -p "$O"
[ -n "$SKIP_RT" ] && [ -f "$O/minijvm_rt.jar" ] || {
  build minijvm_rt "$D/rt/src" "$D/rt/res" -bootclasspath "$O/empty" -extdirs "$O/empty"
  jar uf "$O/minijvm_rt.jar" -C "$D/rt" MIT_LICENSE -C "$D/rt" LICENSE -C "$D/rt" CLASSPATH_EXCEPTION
}
build j2me_api "$D/src" "$D/res" -bootclasspath "$O/minijvm_rt.jar" -extdirs "$O/empty"
ls -la "$O"/*.jar
