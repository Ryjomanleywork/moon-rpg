#!/bin/zsh
# Run both local pilots with their own Godot window.
set -eu
cd "${0:A:h}"
godot="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [[ ! -x "$godot" || ! -x /usr/bin/python3 ]]; then
    echo "Install Godot in Applications and Python 3 via the Xcode Command Line Tools."
    exit 1
fi
if [[ ! -d .godot/imported ]]; then
    "$godot" --headless --path "$PWD" --import
fi
"$godot" --path "$PWD" --max-fps 60 -- --pair --pilot=1 &
first=$!
sleep 1
"$godot" --path "$PWD" --max-fps 60 -- --pair --pilot=2 &
second=$!
wait "$first" "$second"
