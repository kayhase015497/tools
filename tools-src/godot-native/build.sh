#!/usr/bin/env bash
# 編譯 battle_core（Linux 測試用＋Windows 正式用）。需要 scons、g++、mingw-w64；godot-cpp 放在專案外的暫存資料夾
# 用法：tools-src/godot-native/build.sh <暫存資料夾> [linux|windows|all]
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; OUT="$HERE/../../godot/native/bin"; W="${1:?暫存資料夾}"; T="${2:-all}"; mkdir -p "$W" "$OUT"; cd "$W"
[ -d godot-cpp ] || { git init -q godot-cpp; git -C godot-cpp fetch -q --depth 1 https://github.com/godotengine/godot-cpp.git 7d69bf214ce5f4bd2a75ce9047f606bdd536e679; git -C godot-cpp checkout -q FETCH_HEAD; }
for P in linux windows; do
  [ "$T" = all ] || [ "$T" = $P ] || continue
  X=""; CXX=g++; EXT=so; L=""; [ $P = windows ] && { X="use_mingw=yes"; CXX=x86_64-w64-mingw32-g++; EXT=dll; L="-static -static-libgcc -static-libstdc++"; }
  (cd godot-cpp && scons -j4 platform=$P target=template_release arch=x86_64 api_version=4.7 build_profile="$HERE/profile.json" $X)
  LIB=$(ls godot-cpp/bin/*$P.template_release.x86_64.a)
  $CXX -std=c++17 -O3 -fPIC -fno-exceptions -fvisibility=hidden -shared -DNDEBUG -Igodot-cpp/include -Igodot-cpp/gen/include -Igodot-cpp/gdextension "$HERE/src/battle_core.cpp" "$LIB" -o "$OUT/battle_core.x86_64.$EXT" $L -s
done
ls -la "$OUT"
