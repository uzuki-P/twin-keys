#!/usr/bin/env bash
set -euo pipefail

version=$(awk '/^version:/{print $2}' pubspec.yaml)
out="build/windows/$version"
staged=(_apk/twin_keys-"$version"_*.exe)
[[ ${#staged[@]} == 1 && -f ${staged[0]} && -f "$out/Release/twin_keys.exe" ]]
cp windows/runner/resources/twin.ico windows/installer.nsi "$out/"
podman run --rm --network=none -v "$PWD/$out:/work:Z" -w /work \
  localhost/makensis -V2 "-DVERSION=$version" installer.nsi
cp "$out/package.exe" "${staged[0]}"
realpath "${staged[0]}"
