#!/bin/sh
# Locks the file that is open as number 9 for the script that calls this, or fails if another has it. The lock ends with
# that script.
if command -v flock >/dev/null; then exec flock -n 9; else exec lockf -s -t 0 9; fi
