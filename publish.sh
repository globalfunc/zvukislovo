#!/usr/bin/env bash
# Rebuilds the published files from the Claude Design export.
# Usage: ./publish.sh [export-folder]      default: ../website-prototype
# Safe to re-run. It replaces only index.html, _runtime/, assets/ and .nojekyll,
# never writes to the export folder, and does not commit or push.
set -euo pipefail

here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
src="$(cd "${1:-$here/../website-prototype}" && pwd)"
page="$src/HomeV2.dc.html"
charset='<meta charset="utf-8">'
robots='<meta name="robots" content="noindex, nofollow">'

die() { echo "publish.sh: $* (published files left unchanged)" >&2; exit 1; }

[ "$src" != "$here" ] || die "the export folder must not be this folder"
for p in "$page" "$src/_runtime/support.js" "$src/assets"; do
  [ -e "$p" ] || die "missing $p"
done

# Build in a temporary folder first, so a bad export cannot leave a half-built site.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cp "$page" "$tmp/index.html"
cp -R "$src/_runtime" "$src/assets" "$tmp/"
: > "$tmp/.nojekyll"   # without it GitHub Pages skips _runtime/

grep -qF "$charset" "$tmp/index.html" || die "no $charset in HomeV2.dc.html, cannot place the robots tag"
sed -i "0,/$charset/s//&\n$robots/" "$tmp/index.html"
[ "$(grep -cF "$robots" "$tmp/index.html")" -ge 1 ] || die "robots tag was not added"

# Every local file the page names must be in the build.
missing=0
while read -r ref; do
  [ -f "$tmp/$ref" ] || { echo "publish.sh: index.html refers to missing $ref" >&2; missing=1; }
done < <(grep -oE '(assets|_runtime)/[A-Za-z0-9_.-]+\.[A-Za-z0-9]+' "$tmp/index.html" | sort -u)
[ "$missing" -eq 0 ] || die "the export is incomplete"

rm -rf "$here/index.html" "$here/_runtime" "$here/assets" "$here/.nojekyll"
cp -R "$tmp/index.html" "$tmp/_runtime" "$tmp/assets" "$tmp/.nojekyll" "$here/"

echo "Built from $src"
if git -C "$here" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Changes compared with the last commit:"
  git -C "$here" status --short
fi
