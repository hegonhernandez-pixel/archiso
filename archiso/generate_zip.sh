#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/compresso-arch"
cp -R "$root/config" "$root/scripts" "$stage/compresso-arch/"
chmod +x "$stage/compresso-arch/scripts/"*.sh
archive="$PWD/compresso-arch-starter.zip"
(cd "$stage" && zip -r "$stage/starter.zip" compresso-arch)
mv "$stage/starter.zip" "$archive"
printf '%s\n' "$archive"
