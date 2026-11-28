#!/usr/bin/env bash
# Export psz-port (BYO-ROM edition) to HTML5 / WebGL 2.0 (single-threaded).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WEB_OUT="$ROOT/build/web"
GODOT="${GODOT:-godot}"

mkdir -p "$WEB_OUT"
echo "==> Exporting psz-port Web build to $WEB_OUT..."
rm -rf "$WEB_OUT"/*
"$GODOT" --headless --path "$ROOT" --export-release "Web" "$WEB_OUT/index.html"
ls -lh "$WEB_OUT"
