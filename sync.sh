#!/usr/bin/env bash
set -euo pipefail
REPO="$(cd "$(dirname "$0")" && pwd)"
NAME="eigenstate"

konsave -r "$NAME" 2>/dev/null || true
konsave -s "$NAME" -f
konsave -e "$NAME" -f -d "$REPO"
rm -rf "$REPO/konsave" && mkdir -p "$REPO/konsave"
unzip -qo "$REPO/$NAME.knsv" -d "$REPO/konsave"
rm -f "$REPO/$NAME.knsv"   # remove this line if you want to keep the .knsv
