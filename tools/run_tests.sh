#!/bin/sh
# Imports the assets, then runs every test (tests/run_tests.gd). Exits with 0 when all pass.
# The Godot executable is $GODOT, or `godot` on the PATH.
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import
"$GODOT" --headless --fixed-fps 60 --path . res://tests/run_tests.tscn
