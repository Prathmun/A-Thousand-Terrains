#!/bin/bash
# tools/shot.sh name [--seed=3 --minutes=25 ...]: play the game unattended and save a picture to lab_out/name.png
cd "$(dirname "$0")/.."; G=${GODOT:-$(command ls /c/Users/$USERNAME/AppData/Local/Microsoft/WinGet/Packages/GodotEngine*/Godot_v4*console.exe | head -1)}; n=$1; shift
timeout 100 "$G" --path . -- --seed=3 --w=1500 --h=900 "$@" "--shot=$(cygpath -m "$PWD")/lab_out/$n.png" 2>&1 | grep -vE "^Godot|^OpenGL|^Vulkan|^D3D|^$" | cut -c1-300 | head -${LINES_MAX:-12}
