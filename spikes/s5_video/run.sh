#!/bin/bash
# usage: run.sh <speed> <seconds> <log_prefix_name>   (run from the spike folder)
# Copies simple_cairo's runtime DLLs beside the F_code exe (the ec.sh rebuild clears them), then runs.
SP="<scratchpad>/s5"
HERE="$(cd "$(dirname "$0")" && pwd)"
cp /d/prod/simple_cairo/runtime/windows/*.dll "$HERE/EIFGENs/s5_video/F_code/"
cd "$HERE/EIFGENs/s5_video/F_code" && ./s5_video.exe "$SP/s5_test.mp4" "$1" "$2" "$HERE/logs/$3"
