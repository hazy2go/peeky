#!/bin/sh
# Installs the latest Peeky release to /Applications.
set -eu

main() {
  [ "$(uname)" = Darwin ] || { echo "Peeky needs macOS."; exit 1; }
  [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 14 ] || { echo "Peeky needs macOS 14 or later."; exit 1; }

  repo=https://github.com/hazy2go/peeky
  tag=$(curl -fsSLI -o /dev/null -w '%{url_effective}' "$repo/releases/latest" | sed 's|.*/||')
  case "$tag" in v[0-9]*) ;; *) echo "Could not find a release."; exit 1 ;; esac
  zip="Peeky-${tag#v}.zip"

  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  cd "$tmp"
  echo "Downloading Peeky ${tag#v}"
  curl -fsSLO "$repo/releases/download/$tag/$zip"
  curl -fsSLO "$repo/releases/download/$tag/$zip.sha256"
  shasum -a 256 -c "$zip.sha256"
  ditto -x -k "$zip" .
  codesign --verify --strict Peeky.app

  # Copy first, then swap, so a failed copy leaves the old app in place.
  new="/Applications/.Peeky-new.app"
  rm -rf "$new"
  ditto Peeky.app "$new" || { rm -rf "$new"; echo "Could not copy to Applications."; exit 1; }
  pkill -x peeky || true
  rm -rf /Applications/Peeky.app
  mv "$new" /Applications/Peeky.app
  open /Applications/Peeky.app
  echo "Peeky is in your menu bar."
}

main
