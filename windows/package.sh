#!/usr/bin/env bash
set -euo pipefail

version=$(awk '/^version:/{print $2}' pubspec.yaml)
out="build/windows/$version"
shopt -s nullglob
staged=(_apk/twin_keys-"$version"_*.exe)
if [[ ${#staged[@]} != 1 || ! -f ${staged[0]} ]]; then
  printf 'Expected one staged installer for %s in _apk/, found %s. Run just build-exe to build a new version.\n' "$version" "${#staged[@]}" >&2
  exit 1
fi
if [[ ! -f "$out/Release/twin_keys.exe" ]]; then
  printf 'Missing %s/Release/twin_keys.exe. Run just build-exe to rebuild.\n' "$out" >&2
  exit 1
fi
cp windows/runner/resources/twin.ico windows/installer.nsi "$out/"
podman run --rm --network=none -v "$PWD/$out:/work:Z" -w /work \
  localhost/makensis -V2 "-DVERSION=$version" installer.nsi
cp "$out/package.exe" "${staged[0]}"
realpath "${staged[0]}"
